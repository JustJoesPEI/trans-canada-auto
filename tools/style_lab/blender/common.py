import sys, math, json
sys.path.insert(0, '/tmp/bpyenv/lib')
import bpy, bmesh
from mathutils import Vector, Matrix

# Our skeleton (scripts/characters/body_builder.gd BONES), 1.75 m, facing -z.
BONES = [
	["hips", -1, (0.0, 0.93, 0.0)], ["spine", 0, (0.0, 1.05, 0.0)], ["chest", 1, (0.0, 1.27, 0.0)],
	["neck", 2, (0.0, 1.48, 0.0)], ["head", 3, (0.0, 1.57, 0.0)],
	["upper_leg.L", 0, (-0.095, 0.91, 0.0)], ["lower_leg.L", 5, (-0.097, 0.49, 0.0)], ["foot.L", 6, (-0.098, 0.085, 0.0)],
	["upper_leg.R", 0, (0.095, 0.91, 0.0)], ["lower_leg.R", 8, (0.097, 0.49, 0.0)], ["foot.R", 9, (0.098, 0.085, 0.0)],
	["upper_arm.L", 2, (-0.19, 1.43, 0.0)], ["lower_arm.L", 11, (-0.215, 1.155, 0.0)], ["hand.L", 12, (-0.228, 0.915, 0.0)],
	["upper_arm.R", 2, (0.19, 1.43, 0.0)], ["lower_arm.R", 14, (0.215, 1.155, 0.0)], ["hand.R", 15, (0.228, 0.915, 0.0)],
]
# Tails: where each bone points (its child, or a set end).
TAILS = {"head": (0.0, 1.75, 0.0), "foot.L": (-0.1, 0.03, -0.14), "foot.R": (0.1, 0.03, -0.14),
	"hand.L": (-0.235, 0.78, 0.0), "hand.R": (0.235, 0.78, 0.0), "hips": (0.0, 1.05, 0.0)}

def clear():
	bpy.ops.wm.read_factory_settings(use_empty=True)

def load_mh(groups=("body",)):
	"""The MakeHuman base mesh's chosen groups as one object, in game space:
	metres, feet on y = 0, facing -z (turned round), 1.75 m tall. Also
	returns MakeHuman's joint centres, in the same space."""
	verts = []; faces = []; gname = None; joints = {}; jv = {}
	for line in open('/tmp/mh/base.obj'):
		if line.startswith('v '):
			verts.append([float(x) for x in line.split()[1:4]])
		elif line.startswith('g '):
			gname = line.split()[1]
		elif line.startswith('f '):
			idx = [int(t.split('/')[0]) - 1 for t in line.split()[1:]]
			if gname in groups:
				faces.append(idx)
			if gname and gname.startswith('joint-'):
				jv.setdefault(gname, set()).update(idx)
	ground = -8.183; top = 8.4913
	s = 1.75 / (top - ground)
	def tx(v):
		return (-v[0] * s, (v[1] - ground) * s, -v[2] * s)
	for g, ids in jv.items():
		c = [sum(verts[i][k] for i in ids) / len(ids) for k in range(3)]
		joints[g[6:]] = Vector(tx(c))
	used = sorted({i for f in faces for i in f})
	remap = {o: n for n, o in enumerate(used)}
	me = bpy.data.meshes.new('body')
	me.from_pydata([tx(verts[i]) for i in used], [], [[remap[i] for i in f] for f in faces])
	me.update()
	ob = bpy.data.objects.new('body', me)
	bpy.context.scene.collection.objects.link(ob)
	return ob, joints, s

def apply_target(ob, path, w, s, used_map=None):
	pass
