# Style lab (preview only): a street fire hydrant, modelled in Blender.
#
#   python3 -I tools/style_lab/blender/hydrant.py OUT.json
#
# Needs Blender's Python module (pip install bpy), with the path to it in
# BPY_PATH or /tmp/bpyenv/lib. Writes the mesh as JSON (positions, normals,
# sRGB vertex colours with ambient occlusion baked in, triangles), y up,
# metres, the hydrant's foot on y = 0, its big pumper nozzle facing -z (the
# street side).
#
# docs/style.md, "Props and models": built like the real thing, simplified
# one way. A dry-barrel hydrant as on Island streets: a flange bolted to
# the ground, a barrel with a breakaway ring, two hose nozzles and a big
# pumper nozzle with chained caps, a domed bonnet with its five-sided
# operating nut. The colours (red barrel, yellow bonnet and caps) are the
# game's existing hydrant's; Joe's photo should correct them.
import json
import math
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh
from mathutils import Matrix, Vector

OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/hydrant.json'
RED = (0.62, 0.08, 0.06)
YELLOW = (0.88, 0.68, 0.1)
IRON = (0.16, 0.15, 0.14)
CHAIN = (0.3, 0.29, 0.27)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
parts = []


def finish(o, col, smooth=True, bevel=0.0):
	"""Colour an object, smooth it, optionally bevel its hard edges."""
	if bevel > 0.0:
		b = o.modifiers.new('b', 'BEVEL')
		b.width = bevel
		b.segments = 2
		b.limit_method = 'ANGLE'
		bpy.context.view_layer.objects.active = o
		bpy.ops.object.modifier_apply(modifier='b')
	m = o.data
	for p in m.polygons:
		p.use_smooth = smooth
	ca = m.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
	for i in range(len(m.vertices)):
		ca.data[i].color = (col[0], col[1], col[2], 1.0)
	m.color_attributes.active_color = ca
	parts.append(o)
	return o


def lathe(profile, segs, col, name='lathe'):
	"""Revolve [(radius, height), ...] round the y axis (Blender's z here;
	the export swaps axes)."""
	bm = bmesh.new()
	rings = []
	for r, h in profile:
		ring = []
		for i in range(segs):
			a = 2.0 * math.pi * i / segs
			ring.append(bm.verts.new((math.cos(a) * r, math.sin(a) * r, h)))
		rings.append(ring)
	for j in range(len(rings) - 1):
		for i in range(segs):
			i2 = (i + 1) % segs
			try:
				bm.faces.new((rings[j][i], rings[j][i2], rings[j + 1][i2], rings[j + 1][i]))
			except ValueError:
				pass
	bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	me = bpy.data.meshes.new(name)
	bm.to_mesh(me)
	bm.free()
	o = bpy.data.objects.new(name, me)
	scene.collection.objects.link(o)
	return finish(o, col)


def cylinder(r, depth, at, axis, col, segs=16, bevel=0.004):
	bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=depth, location=(0, 0, 0))
	o = bpy.context.active_object
	o.rotation_euler = Vector((0, 0, 1)).rotation_difference(Vector(axis)).to_euler()
	o.location = at
	bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
	return finish(o, col, True, bevel)


# The flange on the ground, its bolts, the barrel (a slight taper), the
# breakaway ring, the bonnet.
lathe([(0.0, 0.0), (0.165, 0.0), (0.165, 0.035), (0.13, 0.05), (0.118, 0.06), (0.112, 0.42), (0.112, 0.43)], 24, RED, 'base')
for i in range(6):
	a = 2.0 * math.pi * (i + 0.5) / 6
	cylinder(0.012, 0.02, (math.cos(a) * 0.145, math.sin(a) * 0.145, 0.045), (0, 0, 1), IRON, 6, 0.002)
lathe([(0.0, 0.42), (0.128, 0.42), (0.132, 0.44), (0.132, 0.455), (0.12, 0.47), (0.0, 0.47)], 24, RED, 'ring')
lathe([(0.0, 0.46), (0.108, 0.46), (0.104, 0.64), (0.116, 0.655), (0.116, 0.675), (0.0, 0.675)], 24, RED, 'barrel')
lathe([(0.0, 0.67), (0.125, 0.67), (0.124, 0.69), (0.11, 0.73), (0.08, 0.77), (0.045, 0.79), (0.0, 0.795)], 24, YELLOW, 'bonnet')
# The operating nut: five-sided, on top.
cylinder(0.026, 0.035, (0, 0, 0.81), (0, 0, 1), YELLOW, 5, 0.003)
# Hose nozzles left and right, the pumper nozzle to the street (-y here,
# -z in the game), each with a hex cap and a chain hanging under it.
for side, r, l in [((1, 0, 0), 0.034, 0.07), ((-1, 0, 0), 0.034, 0.07), ((0, -1, 0), 0.055, 0.075)]:
	d = Vector(side)
	h = 0.53 if r < 0.05 else 0.5
	base = Vector((0, 0, h)) + d * 0.1
	cylinder(r + 0.008, 0.03, base + d * 0.01, side, RED, 16, 0.004)
	cylinder(r, l, base + d * (0.02 + l * 0.5), side, RED, 16, 0.003)
	cylinder(r + 0.012, 0.035, base + d * (0.02 + l + 0.015), side, YELLOW, 6, 0.004)
	# The chain: a few links in a sag from the cap to the barrel.
	tip = base + d * (0.02 + l + 0.015) + Vector((0, 0, -r - 0.012))
	root = Vector((0, 0, h - 0.06)) + d * 0.105
	prev = None
	for i in range(6):
		t = i / 5.0
		p = tip.lerp(root, t) + Vector((0, 0, -0.03 * math.sin(t * math.pi)))
		if prev is not None:
			cylinder(0.004, (p - prev).length, (p + prev) * 0.5, tuple(p - prev), CHAIN, 5, 0.0)
		prev = p

# Bake ambient occlusion (the shade in the joints and under the caps) into
# the colours.
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 64
mat = bpy.data.materials.new('bake')
for o in parts:
	o.data.materials.append(mat)
	ao = o.data.color_attributes.new('AO', 'FLOAT_COLOR', 'POINT')
	o.data.color_attributes.active_color = ao
	o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
scene.render.bake.target = 'VERTEX_COLORS'
bpy.ops.object.bake(type='AO')

out = {"verts": [], "normals": [], "colors": [], "indices": []}
for o in parts:
	m = o.data
	bm = bmesh.new()
	bm.from_mesh(m)
	bmesh.ops.triangulate(bm, faces=bm.faces)
	bm.to_mesh(m)
	bm.free()
	base = len(out["verts"]) // 3
	col = m.color_attributes['Col']
	ao = m.color_attributes['AO']
	# Split normals for smooth and flat faces: one vertex per loop.
	m.calc_loop_triangles() if hasattr(m, 'calc_loop_triangles') else None
	n = 0
	for p in m.polygons:
		ids = []
		for li in p.loop_indices:
			v = m.loops[li].vertex_index
			co = m.vertices[v].co
			nr = m.corner_normals[li].vector if hasattr(m, 'corner_normals') else m.loops[li].normal
			c = col.data[v].color
			k = 0.42 + 0.58 * ao.data[v].color[0]
			# Blender z up, y back here -> the game's y up, z: -y here is -z there.
			out["verts"] += [co.x, co.z, co.y]
			out["normals"] += [nr.x, nr.z, nr.y]
			out["colors"] += [c[0] * k, c[1] * k, c[2] * k]
			ids.append(base + n)
			n += 1
		out["indices"] += [ids[0], ids[2], ids[1]]
print('hydrant: %d triangles' % (len(out["indices"]) // 3))
json.dump(out, open(OUT, 'w'))
