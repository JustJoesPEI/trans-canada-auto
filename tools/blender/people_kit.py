# The game's people, modelled in Blender the way the cars are, as a kit:
# eight bodies (a man and a woman, older, teens and bigger builds), and
# for each, every garment the game dresses people in (Outfit.KINDS and
# the uniforms), hair styles cut to sit under each kind of hat, beards,
# moustaches, glasses and armour. The game puts a person together from
# the parts they wear as one mesh (PeopleKit), so whatever they wear
# they're one draw call, and people dressed alike share it.
#
#   python3 -I tools/blender/people_kit.py --all          every body, in parallel
#   python3 -I tools/blender/people_kit.py man [--count]  one body
#
# Needs Blender's Python module (pip install --target DIR bpy; DIR in
# BPY_PATH, or /tmp/bpyenv/lib). Writes data/people/BODY.json (what's in
# it) and BODY.bin (the parts, one after another; see write()).
#
# The look is the cars' (docs/style.md rule 7): smooth forms with crisp
# creases where real things have edges. Every garment is a shell with a
# real hem that turns under (a panel's shut line); collars, cuffs,
# plackets, pockets, zips, baffles, bands, peaks and soles are their own
# pieces laid on (a car's trim). Under the clothes there's no body
# (docs/models.md rule 10): a garment brings the skin it leaves bare (a
# T-shirt its forearms, shorts their shins). The head is plain and
# smooth: the face is painted on (tools/make_faces.py).
#
# Each vertex carries a palette slot (the person's skin, hair, top, its
# second colour, bottom, shoes, hat... or a fixed one: ink, rubber,
# metal), a shade, a fabric pattern, and where it is on a print, so the
# game colours and prints it per person in the shader without touching
# the mesh. Standard adult proportions until Joe's photos correct them:
# 1.75 m in a relaxed A-pose, facing -z, feet at y = 0, on the game's
# skeleton (BodyBuilder.BONES); the game scales each person to their
# height. Every number is a placed point, not a rule.
import json
import math
import os
import struct
import subprocess
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh
from mathutils import Vector

V = Vector
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, 'data', 'people')

# --- the bodies --------------------------------------------------------------------------
#
# Bare body, metres at 1.75 m: hips, waist, chest as (half width, front,
# back); bust and belly push the front out; build moves the arms (the
# game's `build`); limbs' radii; the neck; the head's width and jaw.

BODIES = {
	'man': dict(sex='m', build=1.0, hips=(0.158, 0.092, 0.103), waist=(0.148, 0.09, 0.092), chest=(0.168, 0.105, 0.098),
		bust=0.0, belly=0.0, neck=0.052, thigh=0.08, knee=0.05, calf=0.053, ankle=0.032, uarm=0.045, farm=0.038, wrist=0.027,
		head=1.0, jaw=1.0),
	'woman': dict(sex='f', build=0.92, hips=(0.172, 0.092, 0.11), waist=(0.13, 0.084, 0.085), chest=(0.152, 0.096, 0.09),
		bust=0.032, belly=0.0, neck=0.046, thigh=0.082, knee=0.047, calf=0.05, ankle=0.029, uarm=0.04, farm=0.034, wrist=0.025,
		head=0.97, jaw=0.92),
	'older_man': dict(sex='m', build=0.98, hips=(0.162, 0.095, 0.104), waist=(0.158, 0.1, 0.094), chest=(0.168, 0.106, 0.1),
		bust=0.0, belly=0.032, neck=0.053, thigh=0.077, knee=0.05, calf=0.05, ankle=0.032, uarm=0.043, farm=0.037, wrist=0.027,
		head=1.0, jaw=1.02),
	'older_woman': dict(sex='f', build=0.92, hips=(0.178, 0.098, 0.112), waist=(0.148, 0.096, 0.09), chest=(0.158, 0.1, 0.094),
		bust=0.034, belly=0.022, neck=0.048, thigh=0.083, knee=0.05, calf=0.051, ankle=0.031, uarm=0.042, farm=0.035, wrist=0.026,
		head=0.97, jaw=0.95),
	'teen_boy': dict(sex='m', build=0.93, hips=(0.145, 0.085, 0.095), waist=(0.135, 0.082, 0.084), chest=(0.152, 0.094, 0.09),
		bust=0.0, belly=0.0, neck=0.047, thigh=0.072, knee=0.046, calf=0.048, ankle=0.03, uarm=0.039, farm=0.033, wrist=0.025,
		head=0.98, jaw=0.9),
	'teen_girl': dict(sex='f', build=0.89, hips=(0.157, 0.085, 0.1), waist=(0.124, 0.08, 0.08), chest=(0.144, 0.09, 0.086),
		bust=0.018, belly=0.0, neck=0.044, thigh=0.074, knee=0.045, calf=0.047, ankle=0.028, uarm=0.037, farm=0.032, wrist=0.024,
		head=0.96, jaw=0.88),
	'big_man': dict(sex='m', build=1.07, hips=(0.186, 0.11, 0.12), waist=(0.19, 0.122, 0.11), chest=(0.196, 0.124, 0.115),
		bust=0.0, belly=0.06, neck=0.06, thigh=0.097, knee=0.059, calf=0.062, ankle=0.036, uarm=0.056, farm=0.046, wrist=0.031,
		head=1.04, jaw=1.1),
	# Children, about 1.1 to 1.45 m: built on the same 1.75 m frame (the game
	# scales them down), with a bigger head for their size.
	'boy': dict(sex='m', build=0.86, hips=(0.135, 0.08, 0.088), waist=(0.13, 0.08, 0.08), chest=(0.14, 0.088, 0.085),
		bust=0.0, belly=0.01, neck=0.04, thigh=0.066, knee=0.043, calf=0.044, ankle=0.027, uarm=0.034, farm=0.03, wrist=0.022,
		head=1.22, jaw=0.85),
	'girl': dict(sex='f', build=0.85, hips=(0.138, 0.08, 0.09), waist=(0.122, 0.078, 0.078), chest=(0.136, 0.086, 0.083),
		bust=0.0, belly=0.008, neck=0.039, thigh=0.066, knee=0.042, calf=0.043, ankle=0.026, uarm=0.033, farm=0.029, wrist=0.021,
		head=1.2, jaw=0.82),
	'big_woman': dict(sex='f', build=1.0, hips=(0.202, 0.11, 0.126), waist=(0.176, 0.118, 0.106), chest=(0.18, 0.118, 0.106),
		bust=0.042, belly=0.04, neck=0.053, thigh=0.098, knee=0.058, calf=0.06, ankle=0.034, uarm=0.051, farm=0.042, wrist=0.029,
		head=1.0, jaw=1.0),
}

# --- palette slots (shaders/person_kit.gdshader) -----------------------------------------
SKIN, HAIR, TOP, TOP2, BOTTOM, BOTTOM2, SHOES, SHOES2, HAT, HAT2 = range(10)
INK, RUBBER, METAL, REFLECT, GEAR, OLIVE = range(10, 16)
# Fixed colours for what people carry (they're never a second colour).
PAPER_BAG, CUP, CUP_RED, CANVAS, WOOD, FRAME = range(16, 22)
# Fabric patterns (as person.gdshader).
P_NONE, P_PLAID, P_DENIM, P_QUILTED, P_RIBBED, P_STRIPES, P_CHECK, P_SMOOTH, P_FACE, P_GREYING = range(10)
# Print spots: which of the person's prints a point shows (person_kit
# shader: front, back, patch, hat), or the face.
S_NONE, S_FRONT, S_BACK, S_PATCH, S_HAT, S_FACE = range(6)

# The game's bones (BodyBuilder.BONES), in order.
HIPS, SPINE, CHEST, NECK, HEAD = 0, 1, 2, 3, 4
UPPER_LEG_L, LOWER_LEG_L, FOOT_L, UPPER_LEG_R, LOWER_LEG_R, FOOT_R = 5, 6, 7, 8, 9, 10
UPPER_ARM_L, LOWER_ARM_L, HAND_L, UPPER_ARM_R, LOWER_ARM_R, HAND_R = 11, 12, 13, 14, 15, 16

B = None # the body being built
BUILD = 1.0
# The head and everything on it (hair, hats, beards, glasses, the painted
# face) are modelled on a standard head and then scaled up from the jaw
# (HEAD_A) by head_scale(): bigger heads (children's especially) grow up
# and out, never down into the collar, and hats, hairlines and the face
# stay where they belong on them.
HEAD_A = 1.552
# A touch bigger than life on everyone: the painted faces read from the
# street (Joe, 2026-11-30: our own silhouette).
HEAD_BIG = 1.05
HEAD_SPACE = False
# Hair on the older bodies greys at the temples (P_GREYING).
HAIR_PAT = 7


def head_scale():
	return HEAD_BIG * 1.0


def smoothstep(a, b, x):
	t = max(0.0, min(1.0, (x - a) / (b - a)))
	return t * t * (3.0 - 2.0 * t)


def to_head(p):
	"""A point modelled on the standard head, on this body's head."""
	hs = head_scale()
	if p.y >= HEAD_A:
		return V((p.x * hs, HEAD_A + (p.y - HEAD_A) * hs, p.z * hs))
	f = 1.0 + (hs - 1.0) * smoothstep(HEAD_A - 0.1, HEAD_A, p.y)
	return V((p.x * f, p.y, p.z * f))


def from_head(p):
	hs = head_scale()
	if p.y >= HEAD_A:
		return V((p.x / hs, HEAD_A + (p.y - HEAD_A) / hs, p.z / hs))
	return p


def in_head(fn, *args):
	global HEAD_SPACE
	HEAD_SPACE = True
	fn(*args)
	HEAD_SPACE = False
# Levels of detail: every piece is a grid of rings, so a lighter level is
# the same grid with every other point round it (and, further off, every
# other ring but the hems and seams), drawn from the same vertices: it
# costs index lists, not memory. Small trim (buttons, badges, frames) is
# left out of the far level. See lod_indices(); the game draws them past
# PeopleKit.LOD_SIZES.
LOD_LEVELS = 2


def seg(n, least=4):
	return n


# --- shapes ------------------------------------------------------------------------------

def ring(c, u, v, ru, rneg, rpos, n, sq=2.0, sq_neg=None, fn=None):
	"""A closed ring of n points round c: u across (half width ru), v the
	other way (rneg on the -v side, rpos on the +v side). A superellipse:
	sq 2 is an ellipse, higher is squarer. With v = Z the -v side is the
	front."""
	n = seg(n)
	pts = []
	for i in range(n):
		t = 2.0 * math.pi * i / n
		cu, sv = math.cos(t), math.sin(t)
		s = sq_neg if (sq_neg and sv < 0.0) else sq
		e = 2.0 / s
		cu = math.copysign(abs(cu) ** e, cu)
		sv = math.copysign(abs(sv) ** e, sv)
		p = c + u * (cu * ru) + v * (sv * (rneg if sv < 0.0 else rpos))
		if fn:
			p = fn(p, t)
		pts.append(p)
	return pts


def mirror_rings(rings, s):
	"""A left side's rings run the other way round, so it faces out too."""
	return [list(reversed(r)) for r in rings] if s < 0 else rings


def interp(rows, y):
	"""Linear between rows (y, a, b, c, ...) at y."""
	if y <= rows[0][0]:
		return rows[0][1:]
	for a, b in zip(rows, rows[1:]):
		if a[0] <= y <= b[0]:
			f = (y - a[0]) / (b[0] - a[0])
			return tuple(a[i] + (b[i] - a[i]) * f for i in range(1, len(a)))
	return rows[-1][1:]


# --- pieces and parts --------------------------------------------------------------------

PARTS = {} # name -> [piece]
PART = None


def part(name):
	global PART
	PART = name
	PARTS[PART] = []


def piece(rings, slot, weigh, cap0=False, cap1=False, crease=(), shade=1.0, levels=0, smooth=50.0,
		pat=P_NONE, second=SKIN, matte=1.0, spots=(), closed=True, small=False):
	"""Lofts rings into one shell and adds it to the current part. `crease`
	lists ring numbers whose loop is a hard edge (a hem's fold, a seam),
	kept crisp through the subdivision. `spots` are the prints that can
	show on it (see print_at)."""
	if HEAD_SPACE:
		rings = [[to_head(p) for p in r] for r in rings]
	bm = bmesh.new()
	vs = [[bm.verts.new(p) for p in r] for r in rings]
	n = len(rings[0])
	faces = []
	for i in range(len(rings) - 1):
		for j in range(n if closed else n - 1):
			k = (j + 1) % n
			faces.append(bm.faces.new((vs[i][j], vs[i][k], vs[i + 1][k], vs[i + 1][j])))
	cent = [sum(r, V()) / len(r) for r in rings]
	# Face the side faces out: from the loft's axis through the middle faces.
	mid = len(rings) // 2 - (1 if len(rings) % 2 == 0 else 0)
	vote = 0.0
	per = n if closed else n - 1
	for f in faces[mid * per:(mid + 1) * per]:
		f.normal_update()
		vote += f.normal.dot(f.calc_center_median() - (cent[mid] + cent[mid + 1]) * 0.5)
	flipped = vote < 0.0
	if flipped:
		for f in faces:
			f.normal_flip()
	cap_flips = {}
	for cap, i, other in ((cap0, 0, 1), (cap1, len(rings) - 1, len(rings) - 2)):
		if cap:
			cf = bm.faces.new(vs[i])
			cf.normal_update()
			cap_flips[i] = cf.normal.dot(cent[i] - cent[other]) < 0.0
			if cap_flips[i]:
				cf.normal_flip()
	# Shaded smooth, but hard along the hems' folds and seams (`crease`)
	# and round the edge of a cap: the cars' crisp edges, without
	# splitting every vertex (a ring of ten turns 36 degrees a face).
	for f in bm.faces:
		f.smooth = True
	hard = set(crease) | {i for i, c in ((0, cap0), (len(rings) - 1, cap1)) if c}
	for i in hard:
		for j in range(n if closed else n - 1):
			e = bm.edges.get((vs[i][j], vs[i][(j + 1) % n]))
			if e:
				e.smooth = False
	me = bpy.data.meshes.new('p')
	bm.to_mesh(me)
	bm.free()
	ob = bpy.data.objects.new('p', me)
	bpy.context.scene.collection.objects.link(ob)
	if levels > 0:
		m = ob.modifiers.new('sub', 'SUBSURF')
		m.levels = levels
		m.render_levels = levels
		m.use_creases = True
		m.use_limit_surface = False
	PARTS[PART].append(dict(ob=ob, slot=slot, shade=shade, weigh=weigh, smooth=smooth, pat=pat, second=second,
		matte=matte, spots=spots, grid=(len(rings), n, closed, flipped, cap_flips, tuple(crease)), small=small))


def tube(path, r, slot, weigh, n=6, shade=1.0, smooth=60.0, matte=1.0, caps=True):
	"""A round tube along a path of points (a lanyard, a strap, a frame)."""
	rings = []
	for i, p in enumerate(path):
		a = path[max(0, i - 1)]
		b = path[min(len(path) - 1, i + 1)]
		t = (b - a).normalized()
		u = t.cross(Z if abs(t.z) < 0.9 else X).normalized()
		v = t.cross(u).normalized()
		rings.append(ring(p, u, v, r, r, r, n))
	piece(rings, slot, weigh, cap0=caps, cap1=caps, levels=0, smooth=smooth, shade=shade, matte=matte, small=r < 0.004)


def block(c, size, slot, weigh, shade=1.0, sq=5.0, matte=1.0, n=10, axis='z', spots=(), pat=P_NONE, second=SKIN):
	"""A rounded box (a pouch, a badge, a buckle): `size` half extents. Small
	ones get fewer points round: they're a few pixels across."""
	hx, hy, hz = size
	if max(hx, hy) < 0.02:
		n = min(n, 6)
	if axis == 'z':
		rings = [ring(c + V((0, 0, dz)), X, Y, hx * f, hy * f, hy * f, n, sq) for dz, f in ((-hz, 0.92), (-hz * 0.6, 1.0), (hz * 0.6, 1.0), (hz, 0.92))]
	else:
		rings = [ring(c + V((0, dy, 0)), X, Z, hx * f, hz * f, hz * f, n, sq) for dy, f in ((-hy, 0.92), (-hy * 0.6, 1.0), (hy * 0.6, 1.0), (hy, 0.92))]
	piece(rings, slot, weigh, cap0=True, cap1=True, levels=0, smooth=35, shade=shade, matte=matte, spots=spots, pat=pat, second=second,
		small=max(hx, hy) < 0.025)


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


def J(x, y, z=0.0):
	return V((x, y, z))


J_SPINE, J_CHEST, J_NECK, J_HEAD, J_TOP = J(0, 1.05), J(0, 1.27), J(0, 1.48), J(0, 1.57), J(0, 1.8)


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
		return TORSO_W(p)
	return [(HIPS, 1.0 - f * 0.6), (ul, f * 0.6)]


# --- the bare body -----------------------------------------------------------------------

def torso_rows():
	"""The bare torso: y, half width, front, back, centre z."""
	hh, hf, hb = B['hips']
	wh, wf, wb = B['waist']
	ch, cf, cb = B['chest']
	bust, belly, nk = B['bust'], B['belly'], B['neck']
	sh = 0.19 * BUILD + 0.014 # the shoulder, round the top of the arm
	return [
		(0.76, hh * 0.8, hf * 0.8, hb * 0.86, 0.0),
		(0.84, hh * 0.96, hf * 0.97, hb * 1.04, 0.0),
		(0.93, hh, hf + belly * 0.35, hb, 0.0),
		(1.05, wh + belly * 0.3, wf + belly, wb, 0.0),
		(1.15, (wh + ch) * 0.5 + belly * 0.25, (wf + cf) * 0.5 + belly * 0.75 + bust * 0.2, (wb + cb) * 0.5, 0.0),
		(1.22, ch, cf + bust * 0.75 + belly * 0.25, cb, 0.0),
		(1.29, ch * 1.03, cf + bust, cb, 0.0),
		(1.36, sh * 0.97, cf * 0.92 + bust * 0.4, cb * 0.96, 0.0),
		(1.42, sh, cf * 0.78, cb * 0.86, 0.0),
		(1.45, sh * 0.95, cf * 0.7, cb * 0.78, 0.002), # a square shoulder line: ours
		(1.47, sh * 0.62, cf * 0.56, cb * 0.64, 0.006),
		(1.49, nk * 1.4, nk * 1.12, nk * 1.22, 0.01),
		(1.51, nk * 1.05, nk, nk * 1.06, 0.012),
	]


T_SQ = 2.3 # the torso's cross-section, a little squarer than an ellipse


def body_at(y):
	hw, rf, rb, zc = interp(torso_rows(), y)
	return hw, rf, rb, zc


def leg_rows():
	"""A bare leg: y, half width, front, back (round its line)."""
	t, kn, c, a = B['thigh'], B['knee'], B['calf'], B['ankle']
	return [(0.07, a * 1.1, a * 1.15, a * 1.2), (0.12, a, a * 1.04, a * 1.08), (0.24, c * 0.82, c * 0.8, c * 0.9),
		(0.36, c, c * 0.92, c * 1.15), (0.5, kn, kn * 1.08, kn), (0.65, t * 0.85, t * 0.88, t * 0.88),
		(0.8, t, t * 1.02, t * 1.05), (0.92, t * 1.05, t * 1.05, t * 1.12)]


def leg_x(s, y):
	H, K, A = leg_joints(s)
	return H.x + (A.x - H.x) * (H.y - y) / (H.y - A.y)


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
	u = V((-a.y, a.x, 0.0))
	if u.x * s < 0:
		u = -u
	return c, a, u


def arm_r(t):
	"""The bare arm's radius t down from the shoulder joint."""
	return interp([(-0.02, B['uarm'] * 0.7), (0.04, B['uarm']), (0.2, B['uarm'] * 0.88), (0.276, B['farm'] * 0.95),
		(0.36, B['farm']), (0.5, B['wrist'])], t)[0]


# --- the head ----------------------------------------------------------------------------

def head_rows():
	h, j, nk = 1.0, B['jaw'], B['neck'] / head_scale() # the neck's own size, under the head's scale
	base = [
		(1.44, nk * 1.07, nk * 1.07, nk * 1.15, 0.01), (1.5, nk * 1.05, nk * 1.05, nk * 1.1, 0.015), (1.535, nk, nk * 0.96, nk, 0.02),
		(1.552, 0.063 * j, 0.07, 0.072, 0.0), (1.57, 0.072 * j, 0.086, 0.086, -0.012), (1.595, 0.081 * (0.5 + 0.5 * j), 0.096, 0.096, -0.012),
		(1.63, 0.087, 0.101, 0.101, -0.008), (1.665, 0.091, 0.104, 0.104, -0.002), (1.7, 0.093, 0.106, 0.106, 0.002),
		(1.735, 0.088, 0.101, 0.101, 0.006), (1.765, 0.07, 0.084, 0.084, 0.01), (1.783, 0.04, 0.05, 0.05, 0.012),
		(1.789, 0.012, 0.015, 0.015, 0.012),
	]
	out = []
	for y, hw, rf, rb, zc in base:
		f = h if y > 1.545 else 1.0
		yy = 1.66 + (y - 1.66) * h if y > 1.545 else y
		out.append((yy, hw * f, rf * f, rb * f, zc * f))
	return out


HN = 18 # points round the head


def head_sq(y):
	return (2.7 if B['sex'] == 'm' else 2.45) if 1.56 < y < 1.61 else 2.35


def head_point(y, t, out=0.0):
	"""The head's surface at height y, angle t round it (t as in ring())."""
	hw, rf, rb, zc = interp(head_rows(), y)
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
	hw, rf, rb, zc = interp(head_rows(), y)
	sq = head_sq(y)
	q = min(abs(x) / hw, 0.999)
	return zc - rf * (1.0 - q ** sq) ** (1.0 / sq)


def around(t):
	"""0 at the face, pi at the back."""
	return abs(math.atan2(math.cos(t), -math.sin(t)))


def build_head():
	part('head')
	ys = [r[0] for r in head_rows()]
	dense = []
	for a, b in zip(ys, ys[1:]):
		dense.append(a)
		if 1.55 <= a < 1.77:
			n = max(1, int(round((b - a) / 0.03)))
			for i in range(1, n):
				dense.append(a + (b - a) * i / n)
	dense.append(ys[-1])
	rings = [[head_point(y, 2.0 * math.pi * i / seg(HN, 8)) for i in range(seg(HN, 8))] for y in dense]
	piece(rings, SKIN, HEAD_W, cap1=True, levels=0, smooth=70, pat=P_FACE, second=HAIR, spots=('face',))
	for s in (-1.0, 1.0):
		x = (0.089 if B['sex'] == 'm' else 0.085) * 1.0 * s
		rings = [ring(V((x + dx * s, 1.656, 0.008)), Z, Y, rz, ry, ry, 8, 2.0) for dx, rz, ry in
			((-0.004, 0.012, 0.022), (0.004, 0.016, 0.027), (0.009, 0.013, 0.024))]
		piece(mirror_rings(rings, s), SKIN, bone_at(HEAD), cap1=True, levels=0, smooth=70, shade=0.95, pat=P_SMOOTH)


def build_hands():
	"""Hands with four fingers you can count, a hand's length (wrist to
	fingertip about 18 cm), a touch chunky as the rest of our people: a
	palm, the fingers side by side with only a hairline between them, each
	curling in a little more than the last toward the little finger, and a
	short thumb along the front. (Two pronged fingers read as claws; one
	shape as mitts: Joe, 2026-11-30.)"""
	# Relaxed; the right hand closed (a coffee, a phone); the left (a bag's
	# handles, a strap); both (a stroller's handle). The other hand relaxed.
	for name, grips in (('hands', ()), ('hands_grip_r', (1.0,)), ('hands_grip_l', (-1.0,)), ('hands_grip', (-1.0, 1.0))):
		part(name)
		for s in (-1.0, 1.0):
			build_hand(s, s in grips)


KNUCKLE_ARC = 0.009  # how far back the outer knuckles sit from the middle ones


def finger(points, radii, w, s):
	"""A finger along points (base to tip), tapering through radii."""
	rings = []
	for i, p in enumerate(points):
		a = points[max(0, i - 1)]
		b = points[min(len(points) - 1, i + 1)]
		t = (b - a).normalized()
		u = t.cross(Z if abs(t.z) < 0.9 else X).normalized()
		v = t.cross(u).normalized()
		rings.append(ring(p, u, v, radii[i], radii[i] * 0.9, radii[i] * 0.9, 4, 2.0))
	piece(rings, SKIN, w, cap1=True, levels=0, smooth=70, pat=P_SMOOTH)


def build_hand(s, grip):
	"""One hand. Gripping (carrying something), the fingers close round
	it, the thumb over them."""
	w = arm_w(s)
	wr = B['wrist'] / 0.027 * 1.08
	# The knuckles round off instead of ending flat: the last rows thin to
	# a dome the fingers grow out of, and their line arcs (the middle
	# knuckles furthest out, the index and little finger's further back).
	# Slim (Joe: the fuller hand "looks swollen"): a palm about as thick
	# as the wrist, not a fist's worth.
	rows = [(0.47, 0.018, 0.024, 2.5), (0.55, 0.016, 0.035, 2.5), (0.594, 0.0155, 0.0365, 2.5), (0.61, 0.0128, 0.033, 2.2),
		(0.619, 0.008, 0.0265, 2.0)]
	rings = []
	for t, ru, rv, sq in rows:
		c, a, u = arm_frame(s, t)
		k = max(0.0, (t - 0.59) / 0.03)
		arc = lambda p, ang, c=c, a=a, k=k: p - a * (KNUCKLE_ARC * k * ((p - c).dot(Z) / (0.04 * wr)) ** 2)
		rings.append(ring(c, u, Z, ru * wr, rv * wr, rv * 0.92 * wr, 8, sq, fn=arc))
	piece(mirror_rings(rings, s), SKIN, w, cap1=True, levels=0, smooth=60, pat=P_SMOOTH)
	# The fingers: index at the front (-z) to the little finger at the
	# back, their lengths and how far each curls toward the palm.
	for off, length, curl, r in ((-0.0252, 0.068, 0.32, 0.0076), (-0.0085, 0.075, 0.38, 0.008),
			(0.0085, 0.07, 0.44, 0.0076), (0.0243, 0.056, 0.5, 0.0067)):
		back = KNUCKLE_ARC * (off / 0.04) ** 2
		c, a, u = arm_frame(s, 0.6 - back)
		base = c + Z * (off * wr)
		if grip:
			# Closed round what's held: out from the knuckle, down and
			# back toward the palm.
			L = length * wr
			pts = [base, base + a * L * 0.48 - u * L * 0.2, base + a * L * 0.3 - u * L * 0.7]
			finger(pts, [r * wr, r * 0.95 * wr, r * 0.75 * wr], w, s)
			continue
		frings = []
		for f, rr in ((0.0, 1.0), (0.55, 0.95), (1.0, 0.78)):
			t = 0.6 - back + length * f
			c, a, u = arm_frame(s, t)
			c = c - u * (length * f) ** 1.6 * curl * 6.0 * wr + Z * (off * wr * (1.0 + 0.12 * f))
			frings.append(ring(c, u, Z, r * rr * wr, r * rr * 0.9 * wr, r * rr * 0.9 * wr, 5, 2.0))
		piece(mirror_rings(frings, s), SKIN, w, cap1=True, levels=0, smooth=70, pat=P_SMOOTH)
	# The thumb: short and thick, along the front of the hand.
	c0, a, u = arm_frame(s, 0.535)
	d = (a * 0.8 + V((0, 0, -1)) * 0.45 - u * 0.25).normalized()
	tu = d.cross(u).normalized()
	start = c0 + V((0, 0, -0.022 * wr)) - u * 0.004
	trings = [ring(start + d * f, u, tu, r * wr, r * 0.85 * wr, r * 0.85 * wr, 6, 2.0) for f, r in
		((0.0, 0.0105), (0.03, 0.0095), (0.052, 0.0058))]
	piece(mirror_rings(trings, s), SKIN, w, cap1=True, levels=0, smooth=70, pat=P_SMOOTH)


# --- tops --------------------------------------------------------------------------------
#
# A top is the torso's shell (the body plus `ease`, hanging straight from
# the chest by `loose`), its hem, collar and front, sleeves and cuffs,
# and the skin it leaves bare.

TOPS = {
	'tshirt': dict(hem=0.885, ease=0.015, loose=0.45, collar='crew', sleeve=0.15, cuff='lip', spots=('front_big', 'back')),
	'longsleeve': dict(hem=0.89, ease=0.014, loose=0.4, collar='crew', cuff='rib', spots=('front_big', 'back')),
	'hoodie': dict(hem=0.865, band='rib', ease=0.02, loose=0.45, collar='hood', cuff='rib', pocket='kangaroo', spots=('front_big', 'back')),
	'flannel': dict(hem=0.845, ease=0.016, loose=0.5, collar='shirt_open', front='placket', pockets='chest', cuff='band',
		pat=P_PLAID, spots=('front_small',)),
	'bomber': dict(hem=0.88, band='rib2', ease=0.026, loose=0.3, puff=0.012, collar='rib2', front='zip', cuff='rib2', matte=0.4,
		spots=('front_small', 'back', 'patch')),
	'denim': dict(hem=0.885, band='band', ease=0.017, loose=0.35, collar='shirt', front='placket', pockets='flaps', cuff='band',
		pat=P_DENIM, spots=('back', 'patch')),
	'varsity': dict(hem=0.89, band='stripes', ease=0.021, loose=0.3, collar='stripes', front='snaps', sleeve_slot=TOP2,
		cuff='stripes', spots=('varsity', 'back')),
	'puffer': dict(hem=0.83, band='elastic', ease=0.03, loose=0.3, baffles=0.09, collar='stand', front='zip', cuff='elastic',
		matte=0.5, spots=('patch',)),
	'jacket': dict(hem=0.872, band='band', ease=0.021, loose=0.35, collar='stand', front='zip', cuff='band',
		spots=('front_small', 'patch')),
	'duty': dict(hem=0.975, tuck=True, ease=0.009, loose=0.0, collar='shirt', cuff='band', kit='duty', # the vest hides the front
		spots=('patch2',)),
	'turnout': dict(hem=0.8, ease=0.038, loose=0.6, collar='tall', front='storm', cuff='band', matte=0.9,
		bands=((0.84, 0.89), (1.275, 1.323)), sleeve_bands=((0.3, 0.345), (0.43, 0.47)), kit='turnout', spots=('back_low', 'patch2')),
	# Island work and weekend clothes.
	'polo': dict(hem=0.885, ease=0.015, loose=0.42, collar='shirt', sleeve=0.14, cuff='band', front='placket_short',
		spots=('front_small', 'back')),
	'jersey': dict(hem=0.84, ease=0.032, loose=0.6, collar='crew', sleeve_ease=0.012, cuff='lip',
		stripes=((0.9, 0.935), (0.95, 0.965)), sleeve_stripes=((0.33, 0.37), (0.385, 0.4)), spots=('front_big', 'back')),
	'hivis': dict(hem=0.89, ease=0.014, loose=0.4, collar='crew', cuff='rib', kit='hivis'),
	'scrubs': dict(hem=0.86, ease=0.017, loose=0.45, collar='vee', sleeve=0.13, cuff='lip', pocket='chest_one',
		spots=('front_small',)),
	'slicker': dict(hem=0.76, ease=0.042, loose=0.7, collar='hood', front='snaps', cuff='band', matte=0.3, spots=('back',)),
	'medic': dict(hem=0.975, tuck=True, ease=0.01, loose=0.0, collar='shirt', front='placket', cuff='band',
		bands=((1.285, 1.323),), sleeve_bands=((0.06, 0.1),), kit='medic', spots=('back_low', 'patch2')),
}

# Where prints go: plane, centre (unscaled), width, height, the person's print.
SPOTS = {
	'front_big': ('front', V((0.0, 1.25, 0.0)), 0.27, 0.27, S_FRONT),
	'front_small': ('front', V((-0.085, 1.35, 0.0)), 0.09, 0.09, S_FRONT),
	'varsity': ('front', V((-0.085, 1.3, 0.0)), 0.12, 0.12, S_FRONT),
	'back': ('back', V((0.0, 1.25, 0.0)), 0.31, 0.31, S_BACK),
	'back_low': ('back', V((0.0, 1.13, 0.0)), 0.29, 0.29, S_BACK),
	'vest_back': ('back', V((0.0, 1.26, 0.0)), 0.27, 0.27, S_BACK),
	'patch': ('left', V((0.0, 1.29, 0.0)), 0.09, 0.09, S_PATCH),
	'patch2': ('both', V((0.0, 1.29, 0.0)), 0.09, 0.09, S_PATCH),
	'hat': ('front', V((0.0, 1.748, 0.0)), 0.09, 0.06, S_HAT),
	'toque': ('front', V((0.0, 1.725, 0.0)), 0.08, 0.055, S_HAT),
}


def print_at(p, n, names):
	"""(u, v, spot, 0) where p shows one of the prints `names`, else zeros."""
	for name in names:
		if name == 'face':
			p = from_head(p)
			if p.z < 0.0:
				return ((p.x + 0.09) / 0.18, (1.75 - p.y) / 0.18, S_FACE, 1.0 if B['sex'] == 'f' else 0.0)
			return (-1.0, -1.0, S_FACE, 1.0 if B['sex'] == 'f' else 0.0)
		plane, c, w, h, spot = SPOTS[name]
		v = (c.y + h * 0.5 - p.y) / h
		if plane == 'front':
			if n.z >= 0.0:
				continue
			u = (c.x + w * 0.5 - p.x) / w
		elif plane == 'back':
			if n.z <= 0.0:
				continue
			u = (p.x - (c.x - w * 0.5)) / w
		else: # the outside of a sleeve: the left (and the right too for 'both')
			if n.x < -0.2 and abs(p.x) > 0.12:
				u = (p.z - (c.z - w * 0.5)) / w
			elif plane == 'both' and n.x > 0.2 and abs(p.x) > 0.12:
				u = (c.z + w * 0.5 - p.z) / w
			else:
				continue
		if -0.6 < u < 1.6 and -0.6 < v < 1.6:
			return (u, v, spot, 0.0)
	return (0.0, 0.0, S_NONE, 0.0)


def top_surface(spec, y):
	"""The top's outer surface at y: half width, front, back, centre z."""
	hw, rf, rb, zc = body_at(y)
	e = spec['ease']
	loose = spec.get('loose', 0.0)
	if y < 1.24 and loose > 0.0:
		# Hanging from the chest: straight down, as much as it's loose.
		ch, cf, cb, _ = body_at(1.24)
		bh, bf, bb, _ = body_at(min(y, 1.1)) # over a belly it falls from that
		hw = max(hw, hw + (ch - hw) * loose)
		rf = max(rf, rf + (max(cf, bf) - rf) * loose)
		rb = max(rb, rb + (cb - rb) * loose * 0.6)
	if spec.get('tuck') and y < 1.0:
		e = e * max(0.0, (y - 0.975) / 0.025) # into the trousers
	elif y < 1.04:
		# Untucked: clear of the trousers' waistband and belt underneath.
		e += 0.014 * min(1.0, (1.04 - y) / 0.05)
	return hw + e, rf + e, rb + e, zc


def build_top(kind):
	spec = TOPS[kind]
	part('top_' + kind)
	pat = spec.get('pat', P_NONE)
	matte = spec.get('matte', 1.0)
	spots = tuple(s for s in spec.get('spots', ()) if s in SPOTS)
	n = 14 if spec.get('baffles') else 16 # the baffles' rings cost enough
	# The torso's rings, bottom to top: the hem's lip turned up inside, the
	# hem, the body (baffles bulging between their seams), the neck's edge
	# turned in under the collar.
	top_y = 1.5 if spec['collar'] in ('crew',) else 1.49
	inner = (0.9, 0.95, 1.0, 1.05, 1.1, 1.15, 1.22, 1.29, 1.36, 1.42, 1.45, 1.47)
	ys = [spec['hem'], spec['hem'] + 0.03] + [y for y in inner if spec['hem'] + 0.03 < y < top_y] + [top_y]
	seams = []
	if spec.get('baffles'):
		y = spec['hem'] + 0.03
		while y < 1.44:
			seams.append(y)
			y += spec['baffles']
		ys = sorted(set(ys + seams + [a + spec['baffles'] * 0.5 for a in seams if a + spec['baffles'] * 0.5 < 1.45]))
	rings, crease = [], []
	hw, rf, rb, zc = top_surface(spec, ys[0])
	rings.append(ring(V((0, ys[0] + 0.015, zc)), X, Z, hw - 0.008, rf - 0.008, rb - 0.008, n, T_SQ))
	for i, y in enumerate(ys):
		hw, rf, rb, zc = top_surface(spec, y)
		puff = 0.0
		if seams:
			for a in seams:
				if a < y < a + spec['baffles']:
					puff = 0.013 * math.sin(math.pi * (y - a) / spec['baffles'])
			if any(abs(y - s) < 1e-6 for s in seams):
				crease.append(len(rings))
		puff += spec.get('puff', 0.0) * math.sin(math.pi * max(0.0, min(1.0, (y - spec['hem']) / (1.45 - spec['hem']))))
		if i == 0:
			crease.append(len(rings))
		rings.append(ring(V((0, y, zc)), X, Z, hw + puff, rf + puff, rb + puff, n, T_SQ))
	crease.append(len(rings) - 1)
	hw, rf, rb, zc = top_surface(spec, ys[-1])
	rings.append(ring(V((0, ys[-1] - 0.012, zc)), X, Z, hw - 0.008, rf - 0.008, rb - 0.008, n, T_SQ))
	# The baffles' seams stay crisp: a lower angle for smoothing across.
	piece(rings, TOP, TORSO_W, crease=crease, pat=pat, second=TOP2, matte=matte, spots=spots,
		smooth=22.0 if seams else 50.0)
	# The hem's band.
	band = spec.get('band')
	if band:
		y0, y1 = spec['hem'], spec['hem'] + (0.045 if band in ('rib', 'rib2', 'stripes') else 0.032)
		slot, bpat, shade = {'rib': (TOP, P_RIBBED, 0.9), 'rib2': (TOP2, P_RIBBED, 1.0), 'stripes': (TOP, P_STRIPES, 1.0),
			'band': (TOP, pat, 0.85), 'elastic': (TOP, P_NONE, 0.8)}[band]
		brings = []
		for y, d in ((y0 - 0.002, -0.003), (y0, 0.004), (y1, 0.004), (y1 + 0.002, -0.002)):
			hw, rf, rb, zc = top_surface(spec, y)
			brings.append(ring(V((0, y, zc)), X, Z, hw + d, rf + d, rb + d, n, T_SQ))
		piece(brings, slot, TORSO_W, levels=0, smooth=45, pat=bpat, second=TOP2, matte=matte, shade=shade)
	build_collar(spec, pat, matte)
	build_front(spec, pat, matte)
	for y0, y1 in spec.get('bands', ()):
		reflective_band(lambda y: top_surface(spec, y), y0, y1, TORSO_W, n)
	for y0, y1 in spec.get('stripes', ()):
		# A jersey's stripes: the second colour, knitted in (flush, crisp).
		rings = []
		for y in (y0, y1):
			hw, rf, rb, zc = top_surface(spec, y)
			rings.append(ring(V((0, y, zc)), X, Z, hw + 0.002, rf + 0.002, rb + 0.002, n, T_SQ))
		piece(rings, TOP2, TORSO_W, levels=0, smooth=40, matte=matte)
	for s in (-1.0, 1.0):
		build_sleeve(spec, s, pat, matte, spots)
	kit = spec.get('kit')
	if kit:
		{'duty': duty_kit, 'turnout': turnout_kit, 'medic': medic_kit, 'hivis': hivis_kit}[kit](spec)


def reflective_band(surface, y0, y1, weigh, n, axis=None):
	"""A hi-vis band (the top's second colour) with a silver stripe along
	its middle, standing proud of the cloth."""
	m0, m1 = y0 + (y1 - y0) * 0.38, y0 + (y1 - y0) * 0.62
	for a, b, slot in ((y0, y1, TOP2), (m0, m1, REFLECT)):
		rings = []
		d = 0.003 if slot == TOP2 else 0.0045
		for y, dd in ((a, d), (b, d)):
			hw, rf, rb, zc = surface(y)
			rings.append(ring(V((0, y, zc)), X, Z, hw + dd, rf + dd, rb + dd, n, T_SQ))
		piece(rings, slot, weigh, levels=0, smooth=40, matte=0.6)


def build_collar(spec, pat, matte):
	c = spec['collar']
	n = 16
	nk = B['neck']
	if c in ('crew', 'rib2', 'stripes'):
		slot, cpat, shade = {'crew': (TOP, P_RIBBED, 0.9), 'rib2': (TOP2, P_RIBBED, 1.0), 'stripes': (TOP, P_STRIPES, 1.0)}[c]
		h = 0.02 if c == 'crew' else 0.035
		rings = [ring(V((0, y, 0.012)), X, Z, r, r - 0.004, r + 0.002, n, 2.0) for y, r in
			((1.465, nk + 0.03), (1.485, nk + 0.022), (1.485 + h, nk + 0.012), (1.483 + h, nk + 0.005), (1.47, nk + 0.004))]
		piece(rings, slot, TORSO_W, levels=0, smooth=45, pat=cpat, second=TOP2, matte=matte, shade=shade)
	elif c == 'vee':
		# A V-neck (scrubs): a band round the neck dipping to a point in
		# front, the skin bare inside it.
		def dip(p, t):
			p.y -= 0.06 * max(0.0, -math.sin(t)) ** 4
			return p
		rings = [ring(V((0, y, 0.012)), X, Z, r, r - 0.004, r + 0.002, n, 2.0, fn=dip) for y, r in
			((1.465, nk + 0.03), (1.485, nk + 0.022), (1.497, nk + 0.016), (1.49, nk + 0.008))]
		piece(rings, TOP, TORSO_W, levels=0, smooth=45, matte=matte, shade=0.9)
		vee = []
		for y, w in ((1.49, 0.032), (1.455, 0.018), (1.425, 0.003)):
			hw, rf, rb, zc = top_surface(spec, min(y, 1.49))
			vee.append(ring(V((0, y, zc - rf + 0.003)), X, Z, w, 0.003, 0.012, 8, 2.0))
		piece(vee, SKIN, TORSO_W, cap1=True, levels=0, smooth=60, pat=P_SMOOTH)
	elif c in ('stand', 'tall'):
		h = 0.075 if c == 'stand' else 0.09
		r0 = nk + (0.03 if c == 'stand' else 0.045)
		rings = [ring(V((0, y, 0.012)), X, Z, r, r - 0.004, r + 0.002, n, 2.0) for y, r in
			((1.455, r0), (1.47, r0 + 0.004), (1.46 + h, r0 - 0.004), (1.463 + h, r0 - 0.01), (1.445 + h, r0 - 0.014))]
		piece(rings, TOP, TORSO_W, levels=0, smooth=45, crease=(), pat=pat if pat != P_DENIM else P_NONE, matte=matte,
			shade=0.92 if c == 'tall' else 1.0)
	elif c in ('shirt', 'shirt_open'):
		def spread(p, t):
			front = max(0.0, -math.sin(t))
			p.y -= (0.03 if c == 'shirt_open' else 0.018) * front ** 6
			return p
		rings = [
			ring(V((0, 1.47, 0.012)), X, Z, nk + 0.018, nk + 0.012, nk + 0.016, n, 2.0),
			ring(V((0, 1.535, 0.014)), X, Z, nk + 0.014, nk + 0.008, nk + 0.014, n, 2.0),
			ring(V((0, 1.532, 0.014)), X, Z, nk + 0.022, nk + 0.014, nk + 0.02, n, 2.0),
			ring(V((0, 1.49, 0.012)), X, Z, nk + 0.038, nk + 0.026, nk + 0.028, n, 2.0, fn=spread),
			ring(V((0, 1.495, 0.012)), X, Z, nk + 0.031, nk + 0.02, nk + 0.022, n, 2.0, fn=spread),
		]
		piece(rings, TOP, TORSO_W, levels=0, smooth=45, pat=pat, second=TOP2, matte=matte)
		if c == 'shirt_open':
			# The open neck: skin in a V down to the first button.
			vee = []
			for y, w in ((1.505, 0.03), (1.47, 0.02), (1.44, 0.004)):
				hw, rf, rb, zc = top_surface(spec, min(y, 1.49))
				vee.append(ring(V((0, y, zc - rf + 0.002)), X, Z, w, 0.003, 0.012, 8, 2.0))
			piece(vee, SKIN, TORSO_W, cap1=True, levels=0, smooth=60, pat=P_SMOOTH)
	elif c == 'hood':
		# The hood down: a thick roll round the back of the neck and
		# shoulders, open at the front, its lining showing.
		rings = []
		for y, r, dz in ((1.44, nk + 0.06, 0.02), (1.47, nk + 0.07, 0.03), (1.51, nk + 0.065, 0.045), (1.53, nk + 0.05, 0.05), (1.535, nk + 0.03, 0.05)):
			def open_front(p, t, y=y):
				f = max(0.0, -math.sin(t))
				p.z += f * 0.05
				p.y -= f * 0.04 * (y - 1.44) / 0.1
				return p
			rings.append(ring(V((0, y, 0.012 + dz)), X, Z, r, r * 0.55, r + 0.02, n, 2.0, fn=open_front))
		piece(rings, TOP, TORSO_W, cap1=True, levels=0, smooth=50, matte=matte)
		# The drawstrings.
		for s in (-1.0, 1.0):
			hw, rf, rb, zc = top_surface(spec, 1.35)
			z = zc - rf
			tube([V((0.035 * s, 1.47, z - 0.004)), V((0.04 * s, 1.4, z - 0.006)), V((0.042 * s, 1.33, z - 0.004))], 0.003,
				TOP, TORSO_W, n=5, shade=0.8)


def build_front(spec, pat, matte):
	f = spec.get('front')
	surf = lambda y: top_surface(spec, y)
	fz = lambda x, y: (lambda s: s[3] - s[1] * (1.0 - min(abs(x) / s[0], 0.999) ** T_SQ) ** (1.0 / T_SQ))(surf(y))
	hem = spec['hem']
	top = 1.47 if spec['collar'] not in ('stand', 'tall') else 1.455
	ys = [y for y in (hem + 0.01, 0.9, 1.0, 1.1, 1.2, 1.29, 1.36, 1.43, top) if hem + 0.005 < y <= top]
	if f == 'placket_short':
		# A polo's: three buttons from the collar down.
		f = 'placket'
		ys = [y for y in ys if y >= 1.3]
	if f in ('placket', 'zip', 'snaps', 'storm'):
		w = {'placket': 0.016, 'zip': 0.006, 'snaps': 0.014, 'storm': 0.034}[f]
		x0 = 0.025 if f == 'storm' else 0.004 if f == 'placket' else 0.0
		slot = INK if f == 'zip' else TOP
		rings = []
		for y in ys:
			if spec.get('tuck') and y < 1.0:
				continue
			rings.append(ring(V((x0, y, fz(x0, y) - 0.001)), X, Z, w, 0.0025, 0.004, 8, 5.0))
		piece(rings, slot, TORSO_W, cap0=True, cap1=True, levels=0, smooth=35, pat=pat if slot == TOP else P_NONE,
			second=TOP2, shade=0.92 if slot == TOP else 1.0, matte=0.4 if slot == INK else matte)
		if f in ('placket', 'snaps', 'storm'):
			for y in [y for y in (0.93, 1.03, 1.13, 1.23, 1.33, 1.41) if y > hem + 0.03 and y >= ys[0] and not (spec.get('tuck') and y < 1.0)]:
				x = x0 + (0.024 if f == 'storm' else 0.0)
				block(V((x, y, fz(x, y) - 0.004)), (0.0055, 0.0055, 0.002), METAL if f == 'snaps' else TOP,
					TORSO_W, shade=0.5 if f == 'placket' else 1.0, sq=2.0, n=6, matte=0.4)
	pockets = spec.get('pockets')
	if pockets:
		for s in (-1.0, 1.0):
			x = 0.075 * s
			for y0, y1, d, shade in ((1.2, 1.3, 0.004, 0.93), (1.282, 1.318, 0.009, 0.72)):
				yc, hy = (y0 + y1) * 0.5, (y1 - y0) * 0.5
				block(V((x, yc, fz(x, yc) - d * 0.5)), (0.046, hy, d * 0.5 + 0.002), TOP, TORSO_W, shade=shade, sq=6.0, n=12,
					pat=pat, second=TOP2, matte=matte)
	if spec.get('pocket') == 'chest_one':
		# One chest pocket, on the left, a pen in it.
		x = -0.075
		block(V((x, 1.25, fz(x, 1.25) - 0.003)), (0.045, 0.05, 0.004), TOP, TORSO_W, shade=0.94, sq=6.0, n=12, matte=matte)
		tube([V((x + 0.02, 1.29, fz(x, 1.29) - 0.006)), V((x + 0.02, 1.32, fz(x, 1.32) - 0.006))], 0.0035, INK, TORSO_W, n=5)
	if spec.get('pocket') == 'kangaroo':
		# A pouch across the front, open at the sides.
		rings = []
		for y in (spec['hem'] + 0.06, 1.0, 1.06):
			hw, rf, rb, zc = surf(y)
			rings.append(ring(V((0, y, fz(0, y) - 0.004)), X, Z, 0.11 if y < 1.05 else 0.085, 0.004, 0.006, 10, 6.0))
		piece(rings, TOP, TORSO_W, cap0=True, cap1=True, levels=0, smooth=35, shade=0.95, matte=matte)


def build_sleeve(spec, s, pat, matte, spots):
	w = arm_w(s)
	slot = spec.get('sleeve_slot', TOP)
	e = spec['ease'] + spec.get('sleeve_ease', 0.0)
	end = spec.get('sleeve', 0.48)
	ln = 10
	# The sleeve's cap starts inside the shoulder and hugs the arm: no puff.
	rows = [(-0.012, 0.026 + e * 0.3), (0.0, 0.042 + e * 0.5)]
	ts = [0.04, 0.1, 0.18, 0.276, 0.38, end]
	seams = []
	if spec.get('baffles'):
		seams = [0.04, 0.125, 0.21, 0.295, 0.38]
		ts = sorted(set([0.04] + seams + [a + 0.0425 for a in seams] + [end]))
	for t in ts:
		if t > end:
			continue
		# Room in the sleeve below the shoulder: a sleeve hangs off the arm.
		r = arm_r(t) + e + (0.004 if t < 0.1 else 0.013)
		if any(abs(t - a - 0.0425) < 1e-6 for a in seams):
			r += 0.011
		rows.append((t, r))
	rings, crease = [], []
	for t, r in rows:
		c, a, u = arm_frame(s, t)
		if any(abs(t - x) < 1e-6 for x in seams):
			crease.append(len(rings))
		rings.append(ring(c, u, Z, r, r, r, ln, 2.0))
	t, r = rows[-1]
	c, a, u = arm_frame(s, t - 0.012)
	rings.append(ring(c, u, Z, r - 0.008, r - 0.008, r - 0.008, ln, 2.0))
	piece(mirror_rings(rings, s), slot, w, cap0=True, crease=crease, smooth=22.0 if seams else 50.0, pat=pat if slot == TOP else P_NONE, second=TOP2,
		matte=0.35 if slot == TOP2 else matte, spots=tuple(x for x in spots if x in ('patch', 'patch2')))
	cuff = spec['cuff']
	if cuff != 'lip':
		cs, cpat, shade = {'rib': (TOP, P_RIBBED, 0.9), 'rib2': (TOP2, P_RIBBED, 1.0), 'stripes': (TOP, P_STRIPES, 1.0),
			'band': (TOP, pat, 0.95), 'elastic': (TOP, P_NONE, 0.8)}[cuff]
		t0, t1 = end - 0.01, end + 0.05
		r = arm_r(t1) + 0.012
		crings = []
		for t, rr in ((t0, r - 0.006), (t0 + 0.002, r), (t1, r), (t1 - 0.012, r - 0.007)):
			c, a, u = arm_frame(s, t)
			crings.append(ring(c, u, Z, rr, rr, rr, 10, 2.0))
		piece(mirror_rings(crings, s), cs, w, levels=0, smooth=45, pat=cpat, second=TOP2, matte=matte, shade=shade)
	for a, b in spec.get('sleeve_stripes', ()):
		rings = []
		for t in (a, b):
			c, aa, u = arm_frame(s, t)
			r = arm_r(t) + e + 0.009
			rings.append(ring(c, u, Z, r, r, r, ln, 2.0))
		piece(mirror_rings(rings, s), TOP2, w, levels=0, smooth=40, matte=matte)
	for a, b in spec.get('sleeve_bands', ()):
		for y0, y1, sl, d in ((a, b, TOP2, 0.003), (a + (b - a) * 0.38, a + (b - a) * 0.62, REFLECT, 0.0045)):
			rings = []
			for t, dd in ((y0, d), (y1, d)):
				c, aa, u = arm_frame(s, t)
				r = arm_r(t) + e + 0.01 + dd
				rings.append(ring(c, u, Z, r, r, r, ln, 2.0))
			piece(mirror_rings(rings, s), sl, w, levels=0, smooth=40, matte=0.6)
	if end < 0.4:
		# A short sleeve: the arm bare below it.
		rings = []
		for t in [end - 0.02, end + 0.06] + [t for t in (0.2, 0.276, 0.36, 0.44, 0.5) if t > end + 0.08]:
			c, a, u = arm_frame(s, t)
			r = arm_r(t)
			rings.append(ring(c, u, Z, r, r, r * 1.05, 10, 2.0))
		piece(mirror_rings(rings, s), SKIN, w, smooth=60, levels=0, pat=P_SMOOTH)


def vest_surface(y, thick):
	"""A vest carrier's outer surface over a tucked shirt."""
	hw, rf, rb, zc = body_at(y)
	narrow = 1.0 + (0.8 - 1.0) * max(0.0, min(1.0, (y - 1.13) / 0.13))
	return (hw + 0.01) * narrow + thick, rf + 0.01 + thick, rb + 0.01 + thick, zc


def duty_kit(spec):
	"""A police officer's vest carrier (the top's second colour), with the
	force's lettering across the back, a badge, name tape, radio and mic,
	two pouches; and the duty belt with its buckle, holster, pouches and
	baton."""
	ys = [1.0, 1.01, 1.11, 1.23, 1.3, 1.4, 1.435]
	rings = []
	for i, y in enumerate(ys):
		edge = i == 0 or i == len(ys) - 1
		hw, rf, rb, zc = vest_surface(y, 0.006 if edge else 0.015)
		rings.append(ring(V((0, y, zc)), X, Z, hw, rf, rb, 12, 3.0))
	piece(rings, TOP2, TORSO_W, cap0=True, cap1=True, levels=0, smooth=40, matte=0.65, spots=('vest_back',))
	vf = lambda y: (lambda s: s[3] - s[1])(vest_surface(y, 0.015))
	nk = B['neck']
	for s in (-1.0, 1.0):
		hw, rf, rb, zc = body_at(1.455)
		block(V((0.075 * BUILD * s, 1.452, zc)), (0.028, 0.012, rb + 0.028), TOP2, TORSO_W, sq=4.0, n=8, matte=0.65)
	block(V((-0.085, 1.355, vf(1.355) - 0.002)), (0.016, 0.02, 0.004), METAL, TORSO_W, sq=3.0, n=8, matte=0.22)
	block(V((0.085, 1.37, vf(1.37) - 0.001)), (0.042, 0.011, 0.003), METAL, TORSO_W, sq=5.0, n=8, shade=0.95)
	block(V((-0.1, 1.2, vf(1.2) - 0.012)), (0.024, 0.05, 0.014), GEAR, TORSO_W, n=8, matte=0.35)
	block(V((0.08 * BUILD, 1.425, vf(1.4) - 0.01)), (0.016, 0.022, 0.012), GEAR, TORSO_W, sq=4.0, n=8, matte=0.35)
	for s in (-1.0, 1.0):
		block(V((0.065 * s, 1.075, vf(1.075) - 0.01)), (0.03, 0.034, 0.011), TOP2, TORSO_W, shade=0.8, n=8, matte=0.65)
	duty_belt(heavy=True)


def duty_belt(heavy):
	hw, rf, rb, zc = body_at(0.957)
	bru, brv = hw + 0.02, max(rf, rb) + 0.02
	rings = []
	for y, d in ((0.927, 0.004), (0.932, 0.014), (0.982, 0.014), (0.987, 0.004)):
		h, f, b, z = body_at(y)
		rings.append(ring(V((0, y, z)), X, Z, h + 0.008 + d, f + 0.008 + d, b + 0.008 + d, 20, 2.6))
	piece(rings, GEAR, chain([(HIPS, J(0, 0.8), J_SPINE)]), levels=0, smooth=40, matte=0.35)
	at = lambda a, y, out: V((math.sin(a) * (bru + out), y, zc - math.cos(a) * (brv + out)))
	hb = bone_at(HIPS)
	block(at(0.0, 0.957, -0.002), (0.024, 0.021, 0.004), METAL, hb, sq=4.0, n=8, matte=0.22)
	if not heavy:
		block(at(1.6, 0.93, 0.014), (0.016, 0.05, 0.026), GEAR, hb, n=8, matte=0.35) # radio
		block(at(-1.65, 0.94, 0.012), (0.012, 0.035, 0.03), GEAR, hb, n=8, matte=0.35)
		block(at(-0.7, 0.92, 0.012), (0.02, 0.05, 0.012), GEAR, hb, sq=4.0, n=8, matte=0.35)
		return
	block(at(1.75, 0.9, 0.02), (0.026, 0.08, 0.045), GEAR, hb, sq=4.0, matte=0.35) # holster
	block(at(-0.6, 0.952, 0.012), (0.034, 0.033, 0.016), GEAR, hb, n=8, matte=0.35)
	block(at(2.65, 0.955, 0.012), (0.028, 0.03, 0.016), GEAR, hb, n=8, matte=0.35)
	block(at(-2.6, 0.955, 0.012), (0.03, 0.028, 0.015), GEAR, hb, n=8, matte=0.35)
	tube([at(-1.7, 0.99, 0.016), at(-1.7, 0.73, 0.016)], 0.012, INK, hb, n=8, matte=0.22) # baton


def hivis_kit(spec):
	"""A hi-vis safety vest (the second colour) over the shirt: open at the
	sides under the arms, two silver bands round, the back printable (a
	crew's name across it)."""
	surf = lambda y: (lambda t: (t[0] + 0.008, t[1] + 0.008, t[2] + 0.008, t[3]))(top_surface(spec, y))
	rings = []
	for i, y in enumerate((0.9, 0.92, 1.05, 1.2, 1.32, 1.42, 1.45)):
		hw, rf, rb, zc = surf(y)
		narrow = 1.0 - 0.12 * smoothstep(1.2, 1.4, y)
		edge = 0.0 if i in (0, 6) else 0.004
		rings.append(ring(V((0, y, zc)), X, Z, hw * narrow + edge, rf + edge, rb + edge, 16, T_SQ))
	piece(rings, TOP2, TORSO_W, levels=0, smooth=45, matte=0.7, crease=(1, 5), spots=('vest_back',))
	for y0, y1 in ((1.0, 1.035), (1.12, 1.155)):
		rings = []
		for y in (y0, y1):
			hw, rf, rb, zc = surf(y)
			rings.append(ring(V((0, y, zc)), X, Z, hw + 0.0065, rf + 0.0065, rb + 0.0065, 16, T_SQ))
		piece(rings, REFLECT, TORSO_W, levels=0, smooth=40, matte=0.5)


def medic_kit(spec):
	duty_belt(heavy=False)


def turnout_kit(spec):
	surf = lambda y: top_surface(spec, y)
	fz = lambda y: (lambda s: s[3] - s[1])(surf(y))
	for y in (0.95, 1.12, 1.38):
		block(V((0.05, y, fz(y) - 0.01)), (0.012, 0.018, 0.006), GEAR, TORSO_W, sq=3.0, n=6, matte=0.25)
	block(V((-0.1, 1.33, fz(1.33) - 0.012)), (0.04, 0.06, 0.016), TOP, TORSO_W, shade=0.92, n=8, matte=0.9)
	block(V((0.09 * BUILD, 1.43, fz(1.42) - 0.012)), (0.016, 0.022, 0.012), GEAR, TORSO_W, sq=4.0, n=8)
	block(V((0.1, 1.22, fz(1.22) - 0.02)), (0.022, 0.05, 0.02), HAT, TORSO_W, sq=3.0, n=8) # the flashlight, helmet yellow


def build_armour(plates):
	"""A plate carrier in olive drab over whatever they wear: a waist band,
	panels front and back to the collarbones, the plates in their pockets."""
	part('armour_%d' % plates)
	ys = [0.99, 1.0, 1.11, 1.23, 1.29, 1.4, 1.435]
	rings = []
	for i, y in enumerate(ys):
		edge = i == 0 or i == len(ys) - 1
		hw, rf, rb, zc = vest_surface(y, (0.006 if edge else 0.016) + 0.022)
		rings.append(ring(V((0, y, zc)), X, Z, hw, rf, rb, 14, 3.0))
	piece(rings, OLIVE, TORSO_W, cap0=True, cap1=True, levels=0, smooth=40, matte=0.6)
	vf = lambda y: (lambda s: (s[3] - s[1], s[3] + s[2], s[0]))(vest_surface(y, 0.038))
	for s in (-1.0, 1.0):
		hw, rf, rb, zc = body_at(1.455)
		block(V((0.075 * BUILD * s, 1.455, zc)), (0.026, 0.014, rb + 0.05), OLIVE, TORSO_W, shade=0.75, sq=4.0, n=8, matte=0.6)
	if plates >= 1:
		block(V((0.0, 1.25, vf(1.23)[1] + 0.008)), (0.105 * BUILD, 0.105, 0.014), OLIVE, TORSO_W, shade=1.2, sq=6.0, n=8)
	if plates >= 2:
		block(V((0.0, 1.27, vf(1.29)[0] - 0.008)), (0.1 * BUILD, 0.1, 0.014), OLIVE, TORSO_W, shade=1.2, sq=6.0, n=8)
	if plates >= 3:
		for s in (-1.0, 1.0):
			f, b, h = vf(1.11)
			block(V((s * (h + 0.006), 1.09, (f + b) * 0.5)), (0.012, 0.055, 0.05), OLIVE, TORSO_W, shade=1.2, sq=6.0, n=8)


# --- bottoms -----------------------------------------------------------------------------

# ease: round the waist and seat; leg_ease: round the legs below the seat
# (real trousers: a straight leg about 14 cm across from the knee down on
# a man, and room through the thigh; at the seat's ease they looked
# sprayed on: the 2027-01-02 fit pass); minr: the narrowest a leg gets,
# hanging straight from the knee, for a man's knee (other bodies scale).
BOTTOMS = {
	'jeans': dict(ease=0.008, leg_ease=0.022, minr=0.07, hem=0.075, pat=P_DENIM, belt=True),
	'trousers': dict(ease=0.007, leg_ease=0.024, minr=0.072, hem=0.07, belt=True),
	'joggers': dict(ease=0.013, leg_ease=0.026, minr=0.0, hem=0.1, cuff=True, waist='rib'),
	'shorts': dict(ease=0.013, leg_ease=0.022, minr=0.082, hem=0.47, belt=True, skin=True),
	'leggings': dict(ease=0.002, minr=0.0, hem=0.1, matte=0.7),
	'skirt': dict(ease=0.006, minr=0.0, hem=0.5, skirt=True, skin=True),
	'turnout': dict(ease=0.03, minr=0.078, hem=0.08, bands=((0.25, 0.29), (0.36, 0.4)), matte=0.9),
	'scrubs': dict(ease=0.02, leg_ease=0.028, minr=0.076, hem=0.07, waist='rib'),
}


def pelvis_surface(spec, y):
	hw, rf, rb, zc = body_at(y)
	e = spec['ease']
	# Low in front it tucks inside the legs (only the seat shows behind),
	# or it shows as a pale patch between the thighs.
	tuck = max(0.0, min(1.0, (0.92 - y) / 0.08))
	if spec.get('leg_ease'):
		# Trousers with room in them: the fly front comes straight down
		# flush with the thighs and the crotch hangs low, not drawn in
		# between the legs ("still too tight round the crotch").
		# As far forward as the thighs' fronts (set back, it sat in their
		# shadow as a dark patch).
		if y < 0.93:
			le = spec['leg_ease']
			f = smoothstep(0.78, 0.9, y)
			thigh = interp(leg_rows(), min(y, 0.92))[1] + le + (e - le) * f
			rf = max(rf + e, thigh + 0.001 - zc) - e
		return hw + e, rf + e, rb + e, zc
	return hw + e, (rf + e) * (1.0 - 0.16 * tuck), rb + e, zc


def build_bottom(kind, extra=None):
	spec = BOTTOMS[kind]
	part('bottom_' + kind + ('_' + extra if extra else ''))
	pat = spec.get('pat', P_NONE)
	matte = spec.get('matte', 1.0)
	# The seat, from the waist down to where the legs go in.
	if spec.get('skirt'):
		# A skirt: from the waist out over the hips, then a straight A-line
		# to the knee, its hem turned under; the legs bare below.
		rings = []
		hb = body_at(0.86)
		for y, flare in ((1.0, 0.0), (0.93, 0.0), (0.86, 0.004), (0.7, 0.02), (spec['hem'], 0.034)):
			hw, rf, rb, zc = pelvis_surface(spec, max(y, 0.86))
			rings.append(ring(V((0, y, zc)), X, Z, hw + flare, rf + flare, rb + flare, 18, 2.2))
		hw, rf, rb, zc = pelvis_surface(spec, 0.86)
		rings.append(ring(V((0, spec['hem'] + 0.015, zc)), X, Z, hw + 0.026, rf + 0.026, rb + 0.026, 18, 2.2))
		w = lambda p: pelvis_w(p) if p.y > 0.84 else [(HIPS, 0.5), (UPPER_LEG_R if p.x > 0 else UPPER_LEG_L, 0.5)]
		piece(rings, BOTTOM, w, crease=(len(rings) - 2,), pat=pat, matte=matte)
	else:
		rings = [ring(V((0, y, zc)), X, Z, hw, rf, rb, 16, 2.2) for y, (hw, rf, rb, zc) in
			((y, pelvis_surface(spec, y)) for y in (0.79, 0.81, 0.86, 0.92, 1.0))]
		if spec.get('leg_ease'):
			# Cut fuller and lower through the crotch: it sits down
			# between the thighs, as wide as the room in the legs.
			# Straight down like the thighs first, so it faces the light as
			# they do (sloping under, it read as a dark V), then under.
			hw, rf, rb, zc = pelvis_surface(spec, 0.81)
			rings[0] = ring(V((0, 0.785, zc)), X, Z, hw * 0.93, rf * 0.97, rb * 0.95, 16, 2.2)
			rings.insert(0, ring(V((0, 0.762, zc)), X, Z, hw * 0.55, rf * 0.6, rb * 0.62, 16, 2.2))
		else:
			rings[0] = ring(V((0, 0.79, 0.005)), X, Z, 0.07, 0.045, 0.06, 16, 2.2)
		piece(rings, BOTTOM, pelvis_w, cap0=True, levels=0, smooth=60, pat=pat, matte=matte)
	# The waistband or belt, seen when a top is tucked in or short.
	if spec.get('belt') or spec.get('waist'):
		rib = spec.get('waist') == 'rib'
		brings = []
		for y, d in ((0.955, 0.002), (0.958, 0.007), (0.997, 0.007), (1.0, 0.002)):
			hw, rf, rb, zc = pelvis_surface(spec, y)
			brings.append(ring(V((0, y, zc)), X, Z, hw + d, rf + d, rb + d, 16, 2.2))
		piece(brings, BOTTOM, TORSO_W, levels=0, smooth=40, shade=0.95 if rib else 0.62, pat=P_RIBBED if rib else P_NONE,
			matte=1.0 if rib else 0.55)
	for s in (-1.0, 1.0):
		build_leg(spec, s, pat, matte, extra)


def build_leg(spec, s, pat, matte, extra):
	w = leg_w(s)
	rows = leg_rows()
	e0, minr, hem = spec['ease'], spec['minr'] * B['knee'] / 0.05, spec['hem']
	le = spec.get('leg_ease', e0)

	def leg_r(v, y):
		"""The trouser leg's radius over a bare leg's v at y: the seat's ease
		at the top, where the leg meets it under the top's hem, the leg's
		own from the upper thigh down, hanging straight from the knee."""
		f = smoothstep(0.78, 0.9, y)
		e = le + (e0 - le) * f
		if spec.get('cuff') and y < 0.3:
			return v + e * (0.6 if y < 0.2 else 1.0)
		return max(v + e, minr * (1.0 - f))

	if not spec.get('skirt'):
		ys = [y for y in (0.92, 0.8, 0.65, 0.5, 0.38, 0.24, 0.12) if y > hem + 0.01] + [hem]
		rings = []
		for y in ys:
			hw, rf, rb = interp(rows, y)
			r = lambda v: leg_r(v, y)
			# Near the top each leg is wider to the inside (the outside seam
			# where it was): the legs meet under the crotch as a real pair's
			# do, with no gap showing the seat's underside. Their backs kept
			# in, inside the seat (out through it they drew its pockets).
			k = 0.014 * smoothstep(0.68, 0.84, y) if spec.get('leg_ease') else 0.0
			rings.append(ring(V((leg_x(s, y) - k * s, y, 0.0)), X, Z, r(hw) + k, r(rf) + (0.006 if y == hem and kind_is(spec, 'jeans') else 0), r(rb) - 1.6 * k, 10, 2.0))
		y = hem
		hw, rf, rb = interp(rows, y)
		r = lambda v: max(v + le, minr) - 0.007
		rings.append(ring(V((leg_x(s, y), y + 0.015, 0.0)), X, Z, r(hw), r(rf), r(rb), 10, 2.0))
		piece(mirror_rings(rings, s), BOTTOM, w, crease=(len(rings) - 2,), pat=pat, matte=matte)
		if spec.get('cuff'):
			crings = []
			for y, d in ((hem - 0.002, -0.002), (hem, 0.004), (hem + 0.05, 0.004), (hem + 0.052, -0.002)):
				hw, rf, rb = interp(rows, y)
				crings.append(ring(V((leg_x(s, y), y, 0.0)), X, Z, leg_r(hw, y) + d, leg_r(rf, y) + d, leg_r(rb, y) + d, 12, 2.0))
			piece(mirror_rings(crings, s), BOTTOM, w, levels=0, smooth=45, pat=P_RIBBED, shade=0.9)
	# Stripes down the outside of each leg, or bands round the shins.
	if extra == 'stripe':
		pts = []
		for y in (0.91, 0.8, 0.65, 0.5, 0.38, 0.28):
			hw, rf, rb = interp(rows, y)
			r = leg_r(hw, y) + 0.0012
			pts.append(ring(V((leg_x(s, y) + r * s, y, 0.0)), Z, X, 0.011, 0.0022, 0.0022, 6))
		piece(mirror_rings(pts, s), BOTTOM2, w, cap0=True, cap1=True, levels=0, smooth=40)
	bands = spec.get('bands', ()) if extra != 'plain' else ()
	if extra == 'bands':
		bands = ((0.28, 0.32), (0.37, 0.41))
	for a, b in bands:
		for y0, y1, sl, d in ((a, b, BOTTOM2, 0.003), (a + (b - a) * 0.38, a + (b - a) * 0.62, REFLECT, 0.0045)):
			rings = []
			for y, dd in ((y0, d), (y1, d)):
				hw, rf, rb = interp(rows, y)
				r = lambda v, y=y: leg_r(v, y) + dd
				rings.append(ring(V((leg_x(s, y), y, 0.0)), X, Z, r(hw), r(rf), r(rb), 10, 2.0))
			piece(mirror_rings(rings, s), sl, w, levels=0, smooth=40, matte=0.6)
	if spec.get('skin'):
		top = hem + 0.02 if not spec.get('skirt') else 0.62
		rings = []
		for y in [y for y in (top, 0.5, 0.36, 0.24, 0.12, 0.07) if y <= top]:
			hw, rf, rb = interp(rows, y)
			rings.append(ring(V((leg_x(s, y), y, 0.0)), X, Z, hw, rf, rb, 10, 2.0))
		piece(mirror_rings(rings, s), SKIN, w, smooth=60, levels=0, pat=P_SMOOTH)


def kind_is(spec, kind):
	return spec is BOTTOMS.get(kind)


# --- shoes -------------------------------------------------------------------------------

def build_shoes(kind):
	part('shoes_' + kind)
	for s in (-1.0, 1.0):
		_, _, A = leg_joints(s)
		x0 = A.x
		w = leg_w(s)
		a = B['ankle'] / 0.032
		if kind == 'sneakers':
			upper = [(0.075, 0.034, 0.05, 0.028), (0.055, 0.042, 0.06, 0.042), (0.0, 0.045, 0.066, 0.046),
				(-0.07, 0.047, 0.055, 0.032), (-0.14, 0.046, 0.046, 0.024), (-0.185, 0.04, 0.043, 0.02), (-0.205, 0.026, 0.042, 0.014)]
			sole = [(0.085, 0.034, 0.018, 0.018), (0.07, 0.044, 0.018, 0.018), (0.0, 0.05, 0.018, 0.018), (-0.07, 0.052, 0.017, 0.017),
				(-0.15, 0.05, 0.017, 0.017), (-0.2, 0.042, 0.018, 0.018), (-0.218, 0.026, 0.019, 0.019)]
			sole_slot, sole_shade = SHOES2, 1.0
		elif kind == 'boots':
			upper = [(0.075, 0.04, 0.066, 0.04), (0.055, 0.047, 0.078, 0.054), (0.0, 0.05, 0.072, 0.05),
				(-0.07, 0.052, 0.06, 0.036), (-0.14, 0.05, 0.052, 0.028), (-0.19, 0.044, 0.049, 0.024), (-0.21, 0.03, 0.048, 0.018)]
			sole = [(0.088, 0.04, 0.02, 0.02), (0.07, 0.05, 0.02, 0.02), (0.02, 0.054, 0.02, 0.02), (-0.01, 0.054, 0.014, 0.014),
				(-0.08, 0.056, 0.014, 0.014), (-0.16, 0.054, 0.014, 0.014), (-0.205, 0.046, 0.015, 0.015), (-0.225, 0.03, 0.016, 0.016)]
			sole_slot, sole_shade = RUBBER, 1.0
			shaft = [ring(V((x0, y, 0.008)), X, Z, r * a, r * a, (r + 0.004) * a, 10, 2.0) for y, r in ((0.13, 0.05), (0.06, 0.052))]
			piece(mirror_rings(shaft, s), SHOES, w, levels=0, smooth=60, matte=0.7)
		elif kind in ('workboots', 'rubber'):
			# Work boots: the boots, with the yellow-stitched welt (the second
			# colour) round the sole and a pull tab. Rubber boots: tall to the
			# shin, glossy, a band round the top, the trousers tucked in.
			upper = [(0.075, 0.042, 0.068, 0.042), (0.055, 0.049, 0.08, 0.056), (0.0, 0.052, 0.074, 0.052),
				(-0.07, 0.054, 0.062, 0.038), (-0.14, 0.052, 0.054, 0.03), (-0.19, 0.047, 0.051, 0.026), (-0.21, 0.033, 0.05, 0.02)]
			sole = [(0.088, 0.042, 0.02, 0.02), (0.07, 0.052, 0.02, 0.02), (0.02, 0.056, 0.02, 0.02), (-0.01, 0.056, 0.015, 0.015),
				(-0.08, 0.058, 0.015, 0.015), (-0.16, 0.056, 0.015, 0.015), (-0.205, 0.048, 0.016, 0.016), (-0.225, 0.032, 0.017, 0.017)]
			sole_slot, sole_shade = RUBBER, 1.0
			top = 0.38 if kind == 'rubber' else 0.14
			# A welly's shaft is a wide tube over the trousers tucked into it
			# (the looser trouser legs of the 2027-01-02 fit pass).
			rows_s = ((top, 0.08), (0.24, 0.078), (0.08, 0.078), (0.05, 0.052)) if kind == 'rubber' else ((top, 0.05), (0.06, 0.054))
			shaft = [ring(V((x0, y, 0.008)), X, Z, r * a, r * a, (r + 0.004) * a, 10, 2.0) for y, r in rows_s]
			piece(mirror_rings(shaft, s), SHOES, w, levels=0, smooth=60, matte=0.25 if kind == 'rubber' else 0.7)
			if kind == 'rubber':
				band = [ring(V((x0, y, 0.008)), X, Z, 0.083 * a, 0.083 * a, 0.087 * a, 10, 2.0) for y in (top - 0.03, top + 0.002)]
				piece(mirror_rings(band, s), SHOES, w, levels=0, smooth=40, shade=0.8, matte=0.25)
			else:
				welt = [ring(V((x0 + 0.003 * s, 0.043, z)), X, Y, hw * 1.06, 0.004, 0.004, 10, 6.0) for z, hw in
					((0.07, 0.052), (0.0, 0.058), (-0.08, 0.06), (-0.16, 0.058), (-0.215, 0.044))]
				piece(mirror_rings(welt, s), SHOES2, w, cap0=True, cap1=True, levels=0, smooth=40, matte=0.8)
		else: # dress shoes: slim, a low heel
			upper = [(0.072, 0.032, 0.048, 0.026), (0.05, 0.038, 0.056, 0.036), (0.0, 0.041, 0.058, 0.04),
				(-0.07, 0.043, 0.048, 0.026), (-0.15, 0.04, 0.04, 0.018), (-0.2, 0.03, 0.037, 0.014), (-0.222, 0.016, 0.036, 0.01)]
			sole = [(0.08, 0.032, 0.012, 0.012), (0.06, 0.04, 0.012, 0.012), (0.03, 0.042, 0.012, 0.012), (0.01, 0.042, 0.006, 0.006),
				(-0.07, 0.044, 0.006, 0.006), (-0.15, 0.042, 0.006, 0.006), (-0.205, 0.032, 0.006, 0.006), (-0.226, 0.016, 0.006, 0.006)]
			sole_slot, sole_shade = RUBBER, 0.6
		toe_out = 0.006 * s
		# A touch big, like the hands: longer to the toe, a little wider.
		upper = [(z * 1.07 if z < 0 else z, hw * 1.06, cy, rv) for z, hw, cy, rv in upper]
		sole = [(z * 1.07 if z < 0 else z, hw * 1.06, cy, rv) for z, hw, cy, rv in sole]
		rings = [ring(V((x0 + toe_out * max(0.0, -z) / 0.2, cy, z)), X, Y, hw, rv, rv, 10, 2.4) for z, hw, cy, rv in upper]
		piece(mirror_rings(rings, s), SHOES, w, cap0=True, cap1=True, levels=0, smooth=60,
			matte=0.35 if kind == 'dress' else 0.25 if kind == 'rubber' else 0.8)
		srings = [ring(V((x0 + toe_out * max(0.0, -z) / 0.2, cy, z)), X, Y, hw, rv, rv, 8, 6.0) for z, hw, cy, rv in sole]
		piece(mirror_rings(srings, s), sole_slot, w, cap0=True, cap1=True, levels=0, smooth=40, shade=sole_shade, pat=P_SMOOTH)


# --- hats --------------------------------------------------------------------------------

def hat_line(kind, t):
	a = around(t)
	if kind == 'cap':
		return 1.716 - 0.03 * (a / math.pi)
	if kind == 'toque':
		return 1.69 - 0.025 * (a / math.pi)
	if kind in ('helmet', 'forage_cap', 'fire_helmet'):
		return 1.697 - 0.012 * (a / math.pi)
	return None


def dome(kind, out0, out1, fr, slot, pat=P_NONE, matte=1.0, spots=(), crease=(), shade=1.0, levels=0):
	ts = [2.0 * math.pi * i / seg(HN, 8) for i in range(seg(HN, 8))]
	rings = []
	for i, f in enumerate(fr):
		r = []
		for t in ts:
			y0 = hat_line(kind, t)
			y = y0 + (1.79 - y0) * f
			out = out0 if i == 0 else out1 + 0.004 * f
			p = head_point(min(y, 1.786), t, out)
			if i == 0:
				p = head_point(y0 + 0.004, t, out0 * 0.6)
			r.append(p)
		rings.append(r)
	piece(rings, slot, HEAD_W, cap1=True, levels=levels, smooth=55, pat=pat, matte=matte, spots=spots, crease=crease, shade=shade)


def build_hat(kind):
	part('hat_' + kind)
	if kind == 'cap':
		dome('cap', 0.009, 0.014, [0.0, 0.0, 0.03, 0.35, 0.62, 0.84, 0.96], HAT, spots=('hat',))
		b = [ring(V((0, 1.806 + dy, 0.012)), X, Z, r, r, r, 8, 2.0) for dy, r in ((-0.004, 0.009), (0.0, 0.009), (0.003, 0.005))]
		piece(b, HAT, HEAD_W, cap1=True, levels=0, smooth=70, shade=0.9)
		peak(capline=hat_line('cap', 1.5 * math.pi) + 0.006, length=0.078, slot=HAT, shade=0.92)
	elif kind == 'toque':
		# Knit, the brim turned up double, a pompom.
		dome('toque', 0.016, 0.02, [0.0, 0.0, 0.04, 0.2, 0.45, 0.7, 0.88, 0.97], HAT, pat=P_RIBBED, spots=('toque',))
		ts = [2.0 * math.pi * i / seg(HN, 8) for i in range(seg(HN, 8))]
		brim = []
		for y_off, out in ((-0.004, 0.017), (0.0, 0.024), (0.04, 0.022)):
			brim.append([head_point(hat_line('toque', t) + y_off, t, out) for t in ts])
		piece(brim, HAT, HEAD_W, levels=0, smooth=45, pat=P_RIBBED, shade=0.88, spots=('toque',))
		b = [ring(V((0, 1.825 + dy, 0.012)), X, Z, r, r, r, 8, 2.0) for dy, r in ((-0.022, 0.016), (-0.008, 0.029), (0.01, 0.027), (0.022, 0.012))]
		piece(b, HAT, HEAD_W, cap0=True, cap1=True, levels=0, smooth=70, pat=P_RIBBED, shade=1.1)
	elif kind == 'forage_cap':
		# A band (the second colour), a crown wider than the head with its
		# front stiffened up, a glossy black peak and a badge.
		rings = []
		for y, hw, hd, zo, sl in ((1.697, 0.1, 0.113, 0.004, HAT2), (1.736, 0.1, 0.113, 0.004, HAT2)):
			rings.append(ring(V((0, y, zo)), X, Z, hw * 1.0, hd * 1.0, hd * 1.0, HN, 2.0))
		piece(rings, HAT2, HEAD_W, levels=0, smooth=45, matte=0.7)
		rings = [ring(V((0, y, zo)), X, Z, hw * 1.0, hd * 1.0, hd * 1.0, HN, 2.0) for y, hw, hd, zo in
			((1.736, 0.101, 0.114, 0.003), (1.765, 0.111, 0.125, -0.003), (1.788, 0.119, 0.133, -0.009), (1.797, 0.114, 0.128, -0.009),
			(1.8, 0.07, 0.08, -0.009), (1.801, 0.012, 0.014, -0.009))]
		piece(rings, HAT, HEAD_W, cap1=True, levels=0, smooth=50, matte=0.9)
		peak(capline=1.697, length=0.07, slot=INK, shade=1.0, matte=0.15)
		block(V((0.0, 1.758, -0.124 * 1.0)), (0.014, 0.017, 0.004), METAL, HEAD_W, sq=3.0, n=8, matte=0.22)
	elif kind == 'fire_helmet':
		# A high dome, a ridge along the top, a hi-vis band, the long brim
		# (longest at the back) and the front shield (the second colour).
		rings = []
		h = 1.0
		for y, hw, hd, zo in ((1.69, 0.104, 0.12, 0.012), (1.725, 0.11, 0.126, 0.01), (1.76, 0.108, 0.124, 0.008),
				(1.8, 0.096, 0.112, 0.006), (1.83, 0.07, 0.084, 0.006), (1.848, 0.03, 0.04, 0.006)):
			rings.append(ring(V((0, y, zo)), X, Z, hw * h, hd * h, hd * h, HN, 2.0))
		piece(rings, HAT, HEAD_W, cap1=True, levels=0, smooth=50, matte=0.2)
		band = [ring(V((0, y, 0.01)), X, Z, (0.111 + d) * h, (0.127 + d) * h, (0.127 + d) * h, HN, 2.0) for y, d in
			((1.735, 0.0), (1.736, 0.003), (1.752, 0.003), (1.753, 0.0))]
		piece(band, TOP2, HEAD_W, levels=0, smooth=40, matte=0.6)
		# The brim: a ring flaring out, long at the back.
		def brim_r(t, k):
			back = max(0.0, math.sin(t))
			return (0.104 + k * (0.035 + 0.07 * back)) * h
		rings = []
		for k, dy in ((0.0, 0.0), (1.0, -0.012), (1.0, -0.02), (0.0, -0.008)):
			r = []
			for i in range(seg(HN, 8)):
				t = 2.0 * math.pi * i / seg(HN, 8)
				rr = brim_r(t, k)
				r.append(V((math.cos(t) * rr, 1.69 + dy - 0.03 * k * max(0.0, math.sin(t)), 0.012 + math.sin(t) * rr * 1.15)))
			rings.append(r)
		piece(rings, HAT, HEAD_W, levels=0, smooth=40, matte=0.2, shade=0.92)
		ridge = [V((0, 1.84, -0.11 * h)), V((0, 1.852, 0.0)), V((0, 1.84, 0.11 * h))]
		tube(ridge, 0.008, HAT, HEAD_W, n=6, shade=0.95)
		block(V((0.0, 1.73, -0.128 * h)), (0.045, 0.055, 0.006), HAT2, HEAD_W, sq=3.0, n=10, matte=0.35, spots=('hat',))


def peak(capline, length, slot, shade, matte=1.0):
	"""A cap's peak: a curved plate out from the forehead, tipped down."""
	outline = []
	M = seg(14, 6)
	for i in range(M + 1):
		ph = math.pi * i / M
		x = 0.094 * 1.0 * math.cos(ph)
		zf = face_z(x * 0.95, capline) - 0.004
		outline.append((x, zf - length * math.sin(ph) ** 0.8))
	for i in range(M - 1, 0, -1):
		ph = math.pi * i / M
		x = 0.094 * 1.0 * math.cos(ph)
		outline.append((x, face_z(x * 0.95, capline) + 0.01))
	def plate(dy):
		pts = []
		for x, z in outline:
			fwd = max(0.0, -(z - face_z(0, capline)))
			curve = 0.012 * (x / 0.094) ** 2
			pts.append(V((x, capline + dy - fwd * 0.18 - curve, z)))
		return pts
	piece([plate(0.0), plate(0.006)], slot, HEAD_W, cap0=True, cap1=True, levels=0, smooth=30, shade=shade, matte=matte)


# --- hair, beards, glasses ---------------------------------------------------------------

HAIR_STYLES = ('short', 'crop', 'bald', 'bob', 'long', 'ponytail', 'afro', 'mullet', 'bun')
HAIRLINES = ('none', 'cap', 'toque', 'helmet')


def hairline(t, style=None):
	a = around(t)
	if a < 0.55:
		y = 1.712
	elif a < 1.15:
		y = 1.712 + (1.672 - 1.712) * (a - 0.55) / 0.6
	else:
		y = 1.672 + (1.6 - 1.672) * min(1.0, (a - 1.15) / 1.15)
	if style in ('short', 'mullet', 'afro'):
		# Not a straight band across the forehead (that read as a helmet):
		# parted on his left, the fringe sweeping a little lower across to
		# the other side, the temples set back a touch.
		x = math.cos(t)
		front = 1.0 - smoothstep(0.35, 0.75, a)
		y += (0.006 * x - 0.003) * front
		y += 0.005 * smoothstep(0.4, 0.62, a) * (1.0 - smoothstep(0.62, 0.95, a))
	elif style in ('ponytail', 'bun'):
		# Pulled back: the hairline a touch higher and rounder.
		y += 0.004 * (1.0 - smoothstep(0.3, 0.9, a))
	return y


# Points round hair with nothing over it: the head's 18 showed as facets
# against the sky (the 2027-01-02 hair pass). Under a hat, 18.
HAIR_N = 24


def crown(last, out):
	"""A last ring over the top of the head: the ring before it drawn in by
	half and lifted clear of the scalp, so the scalp can't show through the
	hair's flat top (it did on the crop, the ponytail and long hair, as a
	bare disc), and the top is a low dome, not a lid."""
	cx = sum(p.x for p in last) / len(last)
	cz = sum(p.z for p in last) / len(last)
	y = max(max(p.y for p in last) + 0.004, 1.791 + out * 0.8)
	return [V((cx + (p.x - cx) * 0.5, y, cz + (p.z - cz) * 0.5)) for p in last]


def build_hair(style, hat):
	part('hair_%s_%s' % (style, hat))
	hn = seg(HAIR_N if hat == 'none' else HN, 8)
	ts = [2.0 * math.pi * i / hn for i in range(hn)]
	hl = (lambda t: hat_line(hat, t) + 0.012) if hat != 'none' else (lambda t: 1.79)
	smooth = dict(slot=HAIR, weigh=HEAD_W, levels=0, smooth=55, pat=HAIR_PAT, matte=0.85)
	if style in ('short', 'crop', 'afro', 'ponytail', 'mullet', 'bun'):
		out_side = {'short': 0.008, 'crop': 0.005, 'afro': 0.03, 'ponytail': 0.005, 'mullet': 0.007, 'bun': 0.005}[style]
		out_top = {'short': 0.014, 'crop': 0.007, 'afro': 0.05, 'ponytail': 0.006, 'mullet': 0.013, 'bun': 0.006}[style]
		if hat != 'none':
			out_side, out_top = min(out_side, 0.012), min(out_top, 0.012)
		fr = [0.0, 0.0, 0.25, 0.5, 0.75, 0.9]
		rings = []
		for i, f in enumerate(fr):
			r = []
			for t in ts:
				y0 = hairline(t, style if hat == 'none' else None)
				y1 = min(hl(t), 1.787)
				if y1 <= y0 + 0.004:
					y1 = y0 + 0.004
				y = y0 + (y1 - y0) * f
				lift = max(0.0, (y - 1.68) / 0.1)
				out = 0.002 if i == 0 else out_side + (out_top - out_side) * lift
				r.append(head_point(y, t, out))
			rings.append(r)
		if hat == 'none':
			rings.append(crown(rings[-1], out_top))
		piece(rings, cap1=(hat == 'none'), crease=(1,), **smooth)
		if style == 'mullet':
			# Business up front: the back hangs to the collar, cut square,
			# under any hat.
			back = [t for t in ts if around(t) > 1.6]
			rows = []
			# Starting inside the top (level with it, the two flickered).
			for y, out in ((1.69, 0.003), (1.62, 0.014), (1.53, 0.016), (1.47, 0.016), (1.468, 0.008)):
				r = []
				for t in back:
					p = head_point(max(y, 1.6), t, out)
					if y < 1.6:
						p = V((p.x * 0.95, y, max(p.z, body_at(1.45)[3] + body_at(1.45)[2] + 0.02)))
					r.append(p)
				rows.append(r)
			w = chain([(HEAD, J(0, 1.75), J(0, 1.6)), (NECK, J(0, 1.6), J(0, 1.42))], 0.05)
			piece(rows, HAIR, w, levels=0, smooth=55, pat=HAIR_PAT, matte=0.85, closed=False, crease=(3,))
		if style == 'bun' and hat in ('none', 'cap'):
			# Pulled up into a bun on the back of the crown.
			b = [ring(V((0, 1.735 + dy, 0.112)), X, Z, r, r, r, 10, 2.0) for dy, r in ((-0.028, 0.012), (-0.018, 0.03), (0.0, 0.036), (0.018, 0.03), (0.028, 0.012))]
			piece(b, HAIR, HEAD_W, cap0=True, cap1=True, levels=0, smooth=60, pat=HAIR_PAT, matte=0.85)
		if style == 'ponytail':
			# Pulled back and tied: a band, the tail hanging down the back.
			path = [V((0, 1.66, 0.104 * 1.0 + 0.004)), V((0, 1.63, 0.125)), V((0, 1.57, 0.135)), V((0, 1.5, 0.13)), V((0, 1.46, 0.125))]
			rr = [0.022, 0.025, 0.022, 0.016, 0.006]
			rings = []
			for i, p in enumerate(path):
				a = path[max(0, i - 1)]
				b = path[min(len(path) - 1, i + 1)]
				d = (b - a).normalized()
				u = X
				v = d.cross(u).normalized()
				rings.append(ring(p, u, v, rr[i], rr[i] * 0.8, rr[i] * 0.8, 8))
			piece(rings, HAIR, chain([(HEAD, J(0, 1.7, 0.1), J(0, 1.6, 0.13)), (NECK, J(0, 1.6, 0.13), J(0, 1.45, 0.13))], 0.04),
				cap1=True, levels=0, smooth=60, pat=HAIR_PAT, matte=0.85)
			tube([V((0, 1.656, 0.11 * 1.0)), V((0, 1.645, 0.118 * 1.0))], 0.024, INK, HEAD_W, n=8)
		return
	if style == 'bald':
		# A fringe of hair round the back and sides, the top bare.
		# Round the back only, thinning out behind the ears: run right
		# round, its empty front drew a line across the forehead and the
		# band read as a headband.
		r0, r1 = [], []
		back = [math.pi * 0.5 + (i / 12.0 - 0.5) * 2.0 * 2.05 for i in range(13)]
		for t in back:
			y0 = hairline(t)
			top = y0 + (1.695 - y0) * smoothstep(1.1, 1.6, around(t))
			if hat != 'none':
				top = min(top, hl(t))
			r0.append(head_point(y0, t, 0.002))
			r1.append(head_point(max(top, y0 + 0.002), t, 0.006))
		piece([r0, r1], closed=False, **smooth)
		return
	# A bob to the jaw, or long hair past the shoulders: the face open,
	# hanging from the widest part of the skull. (The 2027-01-02 bob pass:
	# the bob was a straight-sided helmet, long hair two thin spikes in
	# front of the shoulders, and both ends a sawtooth.)
	bob = style == 'bob'
	side = 1.62 if bob else 1.48 # the ends at the side, under the ear
	low = 1.6 if bob else 1.4 # and down the back
	def bottom(t):
		a = around(t)
		x = math.cos(t)
		if a < 0.62:
			y = hairline(t)
			if bob:
				# A fringe swept across from his right, over the top of
				# the brow on that side, the other side open.
				y -= 0.011 * smoothstep(-0.2, 0.75, -x) * (1.0 - smoothstep(0.3, 0.62, a))
			return y
		if not bob and a < 1.08:
			# Layered: a lock down to the jaw beside the face, the rest
			# falling behind the shoulders (cut straight down the side it
			# came to a point in front of each shoulder, like a fang).
			jaw = 1.585
			if a < 0.9:
				return hairline(t) + (jaw - hairline(t)) * smoothstep(0.62, 0.9, a)
			return jaw + (side - jaw) * smoothstep(0.92, 1.08, a)
		if a < 1.2:
			return side + (hairline(t) - side) * (1.0 - smoothstep(0.62, 1.2, a))
		return side + (low - side) * min(1.0, (a - 1.2) / 1.0)

	def point(y, t, out):
		p = head_point(min(y, 1.786), t)
		if y < 1.705:
			w = head_point(1.705, t)
			if bob:
				# Full over the ears, drawn back in toward the ends: a
				# bob curves under, it doesn't flare.
				d = 1.705 - y
				k = 1.0 + 0.55 * d - 3.2 * max(0.0, d - 0.045) ** 2 * 10.0
				p = V((w.x * k, y, w.z * (1.0 + 0.3 * d)))
			else:
				p = V((w.x * (1.0 + (1.705 - y) * 0.5), y, w.z * (1.0 + (1.705 - y) * 0.3)))
			if y < 1.5 and p.z > 0.0:
				# Over the shoulders and back, lying on the clothes.
				hw, rf, rb, zc = body_at(max(y, 1.3))
				p.z = max(p.z, zc + rb + 0.018)
		return p + (p - V((0.0, p.y if y < 1.705 else 1.655, 0.004))).normalized() * out

	# The ends cut into soft locks round the back and sides, about a hand
	# wide, not alternating points (that was a sawtooth).
	deep = 0.007 if bob else 0.012
	def locks(t):
		return deep * (0.5 + 0.5 * math.cos(t * 7.0)) * smoothstep(0.75, 1.2, around(t))

	fr = [0.0, 0.08, 0.25, 0.45, 0.65, 0.82, 0.93]
	rings = []
	for i, f in enumerate(fr):
		r = []
		for k, t in enumerate(ts):
			b = bottom(t) - locks(t)
			top = min(hl(t), 1.786)
			y = b + (top - b) * f
			out = 0.016 + 0.004 * f if hat == 'none' else 0.012
			p = point(y, t, out)
			if i == 0:
				# The ends' edge turned under, thick: a mass of hair, not
				# the edge of a sheet.
				p = point(b, t, 0.006)
				p.y += 0.01
			r.append(p)
		rings.append(r)
	if hat == 'none':
		rings.append(crown(rings[-1], 0.02))
	w = chain([(HEAD, J(0, 1.75), J(0, 1.6)), (NECK, J(0, 1.6), J(0, 1.38))], 0.05)
	piece(rings, HAIR, w, cap1=(hat == 'none'), levels=0, smooth=55, pat=HAIR_PAT, matte=0.85, crease=(1,))


def build_beard():
	part('beard')
	# Over the jaw and chin, up the cheeks to the sideburns; the mouth left
	# clear (it's painted) between the beard and the moustache.
	ts = [2.0 * math.pi * i / seg(HN, 8) for i in range(seg(HN, 8))]
	front = [t for t in ts if around(t) < 1.75]
	def top(t):
		# Under the mouth in front, along the jaw to the ear: not up the
		# cheeks (that reads as a mask).
		a = around(t)
		return 1.603 if a < 0.32 else 1.603 + (1.64 - 1.603) * min(1.0, (a - 0.32) / 0.6)
	rows = []
	for f, out in ((0.0, 0.002), (0.0, 0.007), (0.5, 0.008), (1.0, 0.006), (1.0, 0.002)):
		r = []
		for t in front:
			y = 1.556 + (top(t) - 1.556) * f
			r.append(head_point(y, t, out))
		rows.append(r)
	piece(rows, HAIR, HEAD_W, levels=0, smooth=55, pat=HAIR_PAT, matte=0.9, closed=False)


def build_moustache():
	part('moustache')
	rings = []
	for x in (-0.026, -0.018, -0.008, 0.0, 0.008, 0.018, 0.026):
		y = 1.623 - 0.006 * (abs(x) / 0.026) ** 2
		rings.append(ring(V((x, y, face_z(x, y) - 0.002)), Z, Y, 0.0045, 0.006, 0.006, 6))
	piece(rings, HAIR, HEAD_W, cap0=True, cap1=True, levels=0, smooth=55, pat=HAIR_PAT, matte=0.9)


def build_sideburns():
	"""Long 70s sideburns, from the hairline down past the ear lobe."""
	part('sideburns')
	for s in (-1.0, 1.0):
		ts = [math.atan2(-0.95, s * 0.31) + d for d in (-0.13, 0.0, 0.13)]
		ts = [t % (2.0 * math.pi) for t in ts]
		rows = [[head_point(y, t, out) for t in ts] for y, out in ((1.598, 0.002), (1.6, 0.005), (1.672, 0.006))]
		piece(rows if s > 0 else [list(reversed(r)) for r in rows], HAIR, HEAD_W, levels=0, smooth=55, pat=HAIR_PAT,
			matte=0.9, closed=False)


def build_aviators():
	"""Aviators: a dark teardrop lens over each eye in a thin gold-ish
	frame, a double bar across the bridge, arms back to the ears."""
	part('aviators')
	z = face_z(0.033, 1.666) - 0.012
	for s in (-1.0, 1.0):
		cx = 0.034 * s
		lens = [ring(V((cx, 1.664, z + dz)), X, Y, 0.0195, 0.0175, 0.012, 12, 2.0) for dz in (0.0015, -0.0015)]
		piece(lens, INK, HEAD_W, cap0=True, cap1=True, levels=0, smooth=60, matte=0.12)
		ear = 0.088 * 1.0 * s
		tube([V((cx + 0.019 * s, 1.674, z)), V((ear, 1.674, -0.04)), V((ear, 1.668, 0.01)), V((ear * 0.98, 1.652, 0.025))], 0.0015,
			METAL, HEAD_W, n=4, matte=0.25, shade=0.9)
	for y in (1.676, 1.67):
		tube([V((-0.016, y, z)), V((0.0, y + 0.002, z - 0.002)), V((0.016, y, z))], 0.0013, METAL, HEAD_W, n=4, matte=0.25, shade=0.9)


def build_glasses():
	part('glasses')
	z = face_z(0.033, 1.666) - 0.012
	for s in (-1.0, 1.0):
		cx = 0.033 * s
		loop = []
		for i in range(11):
			a = 2.0 * math.pi * i / 10
			cu, sv = math.cos(a), math.sin(a)
			loop.append(V((cx + 0.019 * math.copysign(abs(cu) ** 0.6, cu), 1.666 + 0.013 * math.copysign(abs(sv) ** 0.6, sv), z)))
		tube(loop, 0.0016, INK, HEAD_W, n=4, caps=False, matte=0.3)
		ear = 0.088 * 1.0 * s
		tube([V((cx + 0.019 * s, 1.672, z)), V((ear, 1.672, -0.04)), V((ear, 1.666, 0.01)), V((ear * 0.98, 1.65, 0.025))], 0.0016,
			INK, HEAD_W, n=4, matte=0.3)
	tube([V((-0.014, 1.672, z)), V((0.0, 1.676, z - 0.002)), V((0.014, 1.672, z))], 0.0016, INK, HEAD_W, n=4, matte=0.3)


# --- what people carry ---------------------------------------------------------------------
#
# Weighted to the hand that holds it (or the back), so it's part of the
# person's one mesh; HumanoidModel holds the arm for it (`carry` in the
# look). Modelled in the rest pose: a coffee or a phone lies along the hand,
# and comes upright when the elbow bends to hold it.

def build_carry(kind):
	part('carry_' + kind)
	if kind in ('coffee', 'phone'):
		s = 1.0 # the right hand
		w = bone_at(HAND_R)
		c, a, u = arm_frame(s, 0.625)
		c = c - u * 0.052 # in the closed hand
		if kind == 'coffee':
			# A takeout cup, Tim Hardly's red lid and sleeve, upright when
			# the forearm's level: its axis along -z at rest.
			rings = [ring(c + V((0, 0, dz)), X, Y, r, r, r, 12, 2.0) for dz, r in
				((0.05, 0.03), (0.03, 0.032), (-0.06, 0.04), (-0.065, 0.041))]
			piece(rings, CUP, w, cap0=True, levels=0, smooth=50, matte=0.6)
			lid = [ring(c + V((0, 0, dz)), X, Y, r, r, r, 12, 2.0) for dz, r in ((-0.064, 0.043), (-0.074, 0.042), (-0.076, 0.03))]
			piece(lid, CUP_RED, w, cap1=True, levels=0, smooth=40, matte=0.5)
			sleeve = [ring(c + V((0, 0, dz)), X, Y, r, r, r, 12, 2.0) for dz, r in ((0.01, 0.0345), (-0.03, 0.0375))]
			piece(sleeve, CUP_RED, w, levels=0, smooth=40, shade=0.9)
		else:
			block(c + V((0, 0, -0.03)), (0.005, 0.036, 0.075), INK, w, sq=6.0, n=10, axis='y', matte=0.2)
		return
	if kind == 'bag':
		# A paper grocery bag from the left hand by its handles.
		s = -1.0
		w = bone_at(HAND_L)
		c, a, u = arm_frame(s, 0.68)
		top = c + a * 0.04
		rings = [ring(top + a * d, u, Z, 0.07 * f, 0.12 * f, 0.12 * f, 12, 5.0) for d, f in ((0.0, 1.0), (0.24, 1.0), (0.25, 0.96))]
		piece(mirror_rings(rings, s), PAPER_BAG, w, cap1=True, levels=0, smooth=35, matte=1.0)
		for dz in (-0.05, 0.05):
			tube([top + V((0, 0, dz)), c + V((0, 0, dz * 0.3)) - a * 0.01, top + V((0, 0, dz * 0.6))], 0.004, PAPER_BAG, w, n=4, shade=0.85)
		return
	if kind == 'hockey':
		# A hockey bag on the back by its strap over the left shoulder,
		# the stick through the handles, blade up behind the right shoulder.
		w = bone_at(CHEST)
		hw, rf, rb, zc = body_at(1.15)
		back = zc + rb + 0.13
		rings = [ring(V((x, 1.12, back)), Z, Y, 0.12, 0.14, 0.14, 12, 3.0) for x in (-0.36, -0.34, 0.34, 0.36)]
		rings[0] = ring(V((-0.37, 1.12, back)), Z, Y, 0.1, 0.12, 0.12, 12, 3.0)
		rings[-1] = ring(V((0.37, 1.12, back)), Z, Y, 0.1, 0.12, 0.12, 12, 3.0)
		piece(rings, CANVAS, w, cap0=True, cap1=True, levels=0, smooth=40, matte=0.8)
		hw2, rf2, rb2, zc2 = body_at(1.42)
		tube([V((-0.2, 1.2, back - 0.1)), V((-0.12, 1.47, zc2 + rb2 * 0.5)), V((-0.1, 1.44, zc2 - rf2 - 0.01)), V((-0.06, 1.2, zc - rf - 0.03))],
			0.012, INK, w, n=5, matte=0.6)
		stick = [V((0.12, 0.98, back + 0.1)), V((0.3, 1.85, back + 0.02))]
		tube(stick, 0.013, WOOD, w, n=6, matte=0.6)
		# The blade points back, off the top of the stick.
		blade = [ring(V((0.305, 1.85, back + 0.02 + d)), X, Y, 0.008, 0.035, 0.035, 6, 4.0) for d in (0.0, 0.24)]
		piece(blade, INK, w, cap0=True, cap1=True, levels=0, smooth=40, matte=0.5)
		return
	if kind == 'stroller':
		# Pushed ahead with both hands: the handle where the hands come to
		# (HumanoidModel's "stroller" arms), a seat with a hood, four small
		# wheels. On the hips, so it goes where they go.
		w = bone_at(HIPS)
		for x in (-0.24, 0.24):
			tube([V((x, 1.02, -0.42)), V((x * 0.9, 0.6, -0.62)), V((x * 0.9, 0.08, -0.82))], 0.012, FRAME, w, n=4, matte=0.4)
			tube([V((x * 0.9, 0.5, -0.66)), V((x * 0.9, 0.08, -1.12))], 0.011, FRAME, w, n=4, matte=0.4)
			for z in (-0.82, -1.12):
				rings = [ring(V((x * 0.9 + dx, 0.075, z)), Y, Z, 0.07, 0.07, 0.07, 6, 2.0) for dx in (-0.018, 0.018)]
				# Only the wheel's outer face is capped: the inner one faces
				# the other wheel, under the seat, and is never seen.
				piece(rings, RUBBER, w, cap0=x < 0, cap1=x > 0, levels=0, smooth=50)
		tube([V((-0.24, 1.02, -0.42)), V((0.24, 1.02, -0.42))], 0.016, INK, w, n=6, matte=0.5)
		seat = [ring(V((0, y, -0.9 + dz)), X, Z, 0.2, 0.17, 0.17, 8, 3.0) for y, dz in ((0.34, 0.0), (0.68, -0.02))]
		piece(seat, TOP2, w, levels=0, smooth=40, matte=0.8) # open underneath, where nobody looks
		hood = [ring(V((0, 0.68 + dy, -0.84)), X, Z, 0.21, 0.04, 0.17, 8, 2.0) for dy in (0.0, 0.22)]
		piece(hood, TOP2, w, cap1=True, levels=0, smooth=50, shade=0.85, matte=0.8)


# --- write it out ------------------------------------------------------------------------
#
# BODY.bin holds each part one after another, each as blocks of
# little-endian values (n vertices, m indices):
#   positions 3n f32, normals 3n f32,
#   custom0 4n f16 (print or face u, v, spot, extra),
#   custom1 4n u8 (pattern x 16 + its second colour's slot, matte, slot,
#   shade / 2),
#   custom2 2n f16 (z at rest, the way round the body),
#   bones 4n u8, weights 4n u8 (/ 255), indices m i32, then each level of
#   detail's indices.
# BODY.json lists the parts in order with n and m.

WRAP_R = 10 * 0.075 / (2.0 * math.pi) # ten plaid repeats round, meeting at the back


def wrap(p, bone):
	ARM = {UPPER_ARM_L: -1, LOWER_ARM_L: -1, HAND_L: -1, UPPER_ARM_R: 1, LOWER_ARM_R: 1, HAND_R: 1}
	LEG = {UPPER_LEG_L: -1, LOWER_LEG_L: -1, FOOT_L: -1, UPPER_LEG_R: 1, LOWER_LEG_R: 1, FOOT_R: 1}
	cx = 0.0
	if bone in ARM:
		S, E, W = arm_joints(ARM[bone])
		cx = S.x + (W.x - S.x) * max(0.0, min(1.0, (S.y - p.y) / (S.y - W.y)))
	elif bone in LEG:
		cx = 0.096 * LEG[bone]
	return math.atan2(p.x - cx, -p.z) * WRAP_R


def write(name, count):
	dg = bpy.context.evaluated_depsgraph_get()
	blob = bytearray()
	index = {"body": name, "sex": B['sex'], "build": BUILD, "parts": []}
	for pname, pieces in PARTS.items():
		verts = {}
		pos, nor, c0, c1, c2, bones, weights, idx = [], [], [], [], [], [], [], []
		lods = [[] for _ in range(LOD_LEVELS)]
		tris = 0
		for pc in pieces:
			ob = pc['ob']
			me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
			bm = bmesh.new()
			bm.from_mesh(me)
			bmesh.ops.triangulate(bm, faces=bm.faces, quad_method='BEAUTY', ngon_method='EAR_CLIP')
			bm.to_mesh(me)
			bm.free()
			# Normals per corner: smooth, split only at the sharp edges.
			cn = me.corner_normals
			rep = {} # each of the piece's vertices: the first exported copy
			for poly in me.polygons:
				ids = []
				for li in poly.loop_indices:
					v = me.vertices[me.loops[li].vertex_index]
					nn = V(cn[li].vector)
					key = (round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5), round(nn.x, 3), round(nn.y, 3), round(nn.z, 3), id(pc))
					if key not in verts:
						verts[key] = len(pos) // 3
						pos += [v.co.x, v.co.y, v.co.z]
						nor += [nn.x, nn.y, nn.z]
						ws = sorted(pc['weigh'](v.co), key=lambda bw: -bw[1])[:4]
						tot = sum(w for _, w in ws)
						ws = [(b, w / tot) for b, w in ws] + [(0, 0.0)] * (4 - len(ws))
						bones += [b for b, _ in ws]
						# Weights in 255ths, still adding up to one.
						q = [int(round(w * 255)) for _, w in ws]
						q[0] += 255 - sum(q)
						weights += q
						c2 += [v.co.z, wrap(v.co, ws[0][0])]
						c0 += list(print_at(v.co, nn, pc['spots'])) if pc['spots'] else [0.0, 0.0, 0.0, 0.0]
						c1 += [pc['pat'] * 16 + pc['second'], int(round(pc['matte'] * 255)), pc['slot'],
							min(255, int(round(pc['shade'] * 127.5)))]
					ids.append(verts[key])
					rep.setdefault(v.index, verts[key])
				# Godot's front faces wind the other way round from Blender's.
				idx += [ids[0], ids[2], ids[1]]
				tris += 1
			bpy.data.meshes.remove(me)
			for k in range(LOD_LEVELS):
				for tri in lod_indices(pc, k + 1):
					lods[k] += [rep[tri[0]], rep[tri[2]], rep[tri[1]]] # wound for Godot
		n, m = len(pos) // 3, len(idx)
		blob += struct.pack('<%df' % (3 * n), *pos)
		blob += struct.pack('<%df' % (3 * n), *nor)
		blob += struct.pack('<%de' % (4 * n), *c0)
		blob += bytes(c1)
		blob += struct.pack('<%de' % (2 * n), *c2)
		blob += bytes(bones)
		blob += bytes(weights)
		blob += struct.pack('<%di' % m, *idx)
		for lod in lods:
			blob += struct.pack('<%di' % len(lod), *lod)
		index["parts"].append({"name": pname, "verts": n, "indices": m, "lods": [len(l) for l in lods]})
		if count:
			print('  %-24s %6d triangles, far %s' % (pname, tris, ' '.join(str(len(l) // 3) for l in lods)))
	os.makedirs(OUT_DIR, exist_ok=True)
	open(os.path.join(OUT_DIR, name + '.bin'), 'wb').write(godot_compressed(bytes(blob)))
	json.dump(index, open(os.path.join(OUT_DIR, name + '.json'), 'w'), indent=1)
	print('%s: %d parts, %.1f MB' % (name, len(PARTS), len(blob) / 1e6))


def lod_indices(pc, level):
	"""The piece's triangles at a level of detail, as its own vertex
	numbers (ring by ring, as piece() made them): every other point round
	(every third far off, on a big ring), every other ring far off but the
	ends and the creased hems and seams; small trim left out far off."""
	R, n, closed, flipped, cap_flips, crease = pc['grid']
	if pc['small'] and level >= 2:
		return []
	step = 1 if n < 8 else (3 if level >= 2 and n >= 15 else 2)
	js = list(range(0, n, step))
	if not closed and js[-1] != n - 1:
		js.append(n - 1)
	rs = list(range(R))
	if level >= 2 and R > 3:
		keep = {0, R - 1, 1, R - 2} | set(crease)
		rs = [i for i in rs if i in keep or i % 2 == 0]
	vid = lambda i, j: i * n + j
	out = []
	pairs = list(zip(js, js[1:])) + ([(js[-1], js[0])] if closed and len(js) > 2 else [])
	for a, b in zip(rs, rs[1:]):
		for j, k in pairs:
			q = [(vid(a, j), vid(a, k), vid(b, k)), (vid(a, j), vid(b, k), vid(b, j))]
			for t in q:
				out.append((t[0], t[2], t[1]) if flipped else t)
	for i, fl in cap_flips.items():
		ring_js = js if closed else js
		for x in range(1, len(ring_js) - 1):
			t = (vid(i, ring_js[0]), vid(i, ring_js[x]), vid(i, ring_js[x + 1]))
			out.append((t[0], t[2], t[1]) if fl else t)
	return out


def godot_compressed(data, block=1 << 16):
	"""Godot's compressed file (FileAccess.open_compressed, DEFLATE): a
	third of the size, read back with seeking as if it weren't."""
	import zlib
	blocks = [data[i:i + block] for i in range(0, len(data) // block * block + 1, block)]
	packed = [zlib.compress(b, 9) for b in blocks]
	head = b'GCPF' + struct.pack('<III', 1, block, len(data)) + b''.join(struct.pack('<I', len(p)) for p in packed)
	return head + b''.join(packed)


def build(name, count=False):
	global B, BUILD
	B = BODIES[name]
	BUILD = B['build']
	for o in list(bpy.data.objects):
		bpy.data.objects.remove(o)
	PARTS.clear()
	build_parts(name)
	write(name, count)


def build_parts(name):
	global HAIR_PAT
	HAIR_PAT = P_GREYING if name.startswith('older') else P_SMOOTH
	child = name in ('boy', 'girl')
	in_head(build_head)
	build_hands()
	for kind in TOPS:
		build_top(kind)
	for kind in BOTTOMS:
		build_bottom(kind)
	build_bottom('trousers', 'stripe')
	build_bottom('trousers', 'bands')
	for kind in ('sneakers', 'boots', 'dress', 'workboots', 'rubber'):
		build_shoes(kind)
	for kind in ('cap', 'toque', 'forage_cap', 'fire_helmet'):
		in_head(build_hat, kind)
	for style in HAIR_STYLES:
		for hat in HAIRLINES:
			in_head(build_hair, style, hat)
	if B['sex'] == 'm' and not name.startswith('teen') and not child:
		in_head(build_beard)
		in_head(build_moustache)
		in_head(build_sideburns)
	in_head(build_glasses)
	in_head(build_aviators)
	for plates in (1, 2, 3):
		build_armour(plates)
	for kind in ('coffee', 'phone', 'bag', 'hockey') + (() if child else ('stroller',)):
		build_carry(kind)


if __name__ == '__main__':
	args = [a for a in sys.argv[1:] if not a.startswith('--')]
	if '--all' in sys.argv:
		procs = [subprocess.Popen([sys.executable, '-I', os.path.abspath(__file__), b]) for b in BODIES]
		sys.exit(max(p.wait() for p in procs))
	for name in args or ['man']:
		build(name, '--count' in sys.argv)
