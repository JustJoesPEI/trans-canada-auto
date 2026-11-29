# Style lab (preview only): bakes ambient occlusion (the soft shade where
# things are close together: armpits, collars, under bumpers, in panel
# gaps, round the wheels) for meshes the game built, so the game can
# multiply it into their vertex colours. Nothing about the mesh changes:
# one value per vertex, in the order given.
#
#   python3 -I tools/style_lab/blender/bake_ao.py IN.json OUT.json [distance]
#
# IN: {"meshes": [{"verts": [x, y, z, ...], "indices": [...]}, ...]} in one
# space, y up (all of them occlude each other, with the ground at y = 0).
# OUT: {"ao": [[a, ...], ...]}, 0 (shut in) to 1 (open), per vertex.
import json
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh

src, dst = sys.argv[1], sys.argv[2]
dist = float(sys.argv[3]) if len(sys.argv) > 3 else 0.6
data = json.load(open(src))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
scene.world = bpy.data.worlds.new('w')
scene.world.light_settings.distance = dist
mat = bpy.data.materials.new('bake')
objs = []
for i, m in enumerate(data["meshes"]):
	v = m["verts"]
	pts = [(v[j], v[j + 1], v[j + 2]) for j in range(0, len(v), 3)]
	ix = m["indices"]
	tris = [(ix[j], ix[j + 1], ix[j + 2]) for j in range(0, len(ix), 3)]
	me = bpy.data.meshes.new('m%d' % i)
	me.from_pydata(pts, [], tris)
	me.validate(clean_customdata=False)
	for p in me.polygons:
		p.use_smooth = True
	me.materials.append(mat)
	ao = me.color_attributes.new('AO', 'FLOAT_COLOR', 'POINT')
	me.color_attributes.active_color = ao
	o = bpy.data.objects.new('m%d' % i, me)
	scene.collection.objects.link(o)
	objs.append(o)
# The ground, so the underside darkens (not baked itself).
gm = bpy.data.meshes.new('g')
gm.from_pydata([(-20, 0, -20), (20, 0, -20), (20, 0, 20), (-20, 0, 20)], [], [(0, 1, 2, 3)])
g = bpy.data.objects.new('g', gm)
scene.collection.objects.link(g)
for o in objs:
	o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
scene.render.bake.target = 'VERTEX_COLORS'
bpy.ops.object.bake(type='AO')
out = {"ao": []}
for o, m in zip(objs, data["meshes"]):
	a = o.data.color_attributes['AO'].data
	n = len(m["verts"]) // 3
	# from_pydata keeps the vertex order; validate() may drop none here.
	out["ao"].append([a[i].color[0] if i < len(a) else 1.0 for i in range(n)])
json.dump(out, open(dst, 'w'))
print('baked', [len(x) for x in out["ao"]])
