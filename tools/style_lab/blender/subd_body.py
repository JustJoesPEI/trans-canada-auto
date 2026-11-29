# Style lab (preview only): a car body the way car modellers build one:
# a coarse cage of panels, the lines that must stay sharp creased (the
# shoulder, the character line, the sills, every edge of the glass, the
# rims of the nose and tail), then Catmull-Clark subdivision. Smooth
# panels, crisp lines.
#
#   python3 -I tools/style_lab/blender/subd_body.py CAGE.json BODY.json [levels]
#
# CAGE (diecast_car.gd cage()): verts, faces (vertex lists), parts and
# colours per face, creases [a, b, weight]. BODY: verts, normals, colors
# (per triangle), parts (per triangle), indices.
import json
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh

src, dst = sys.argv[1], sys.argv[2]
levels = int(sys.argv[3]) if len(sys.argv) > 3 else 2
d = json.load(open(src))
bpy.ops.wm.read_factory_settings(use_empty=True)
v = d["verts"]
pts = [(v[i], v[i + 1], v[i + 2]) for i in range(0, len(v), 3)]
part_names = sorted(set(d["parts"]))
bm = bmesh.new()
bv = [bm.verts.new(p) for p in pts]
bm.verts.ensure_lookup_table()
mat_l = bm.faces.layers.int.new('part')
col_l = [bm.faces.layers.float.new('c%d' % k) for k in range(4)]
made = 0
for f, part, col in zip(d["faces"], d["parts"], d["colours"]):
	vs = []
	for i in f:
		if not vs or vs[-1] is not bv[i]:
			vs.append(bv[i])
	if len(vs) > 2 and vs[0] is vs[-1]:
		vs.pop()
	uniq = []
	for x in vs:
		if x not in uniq:
			uniq.append(x)
	if len(uniq) < 3:
		continue
	try:
		face = bm.faces.new(uniq)
	except ValueError:
		continue
	face[mat_l] = part_names.index(part)
	for k in range(4):
		face[col_l[k]] = col[k]
	made += 1
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new('cage')
bm.to_mesh(me)
bm.free()
ob = bpy.data.objects.new('cage', me)
bpy.context.scene.collection.objects.link(ob)
# Creases: the listed edges, and every edge between two parts (the glass).
bm = bmesh.new()
bm.from_mesh(me)
bm.verts.ensure_lookup_table()
bm.edges.ensure_lookup_table()
cl = bm.edges.layers.float.get('crease_edge') or bm.edges.layers.float.new('crease_edge')
ml = bm.faces.layers.int['part']
by_pos = {}
for e in bm.edges:
	key = tuple(sorted([tuple(round(c, 5) for c in e.verts[0].co), tuple(round(c, 5) for c in e.verts[1].co)]))
	by_pos[key] = e
for a, b, w in d["creases"]:
	key = tuple(sorted([tuple(round(c, 5) for c in pts[a]), tuple(round(c, 5) for c in pts[b])]))
	e = by_pos.get(key)
	if e is not None:
		e[cl] = max(e[cl], w)
for e in bm.edges:
	if len(e.link_faces) == 2 and e.link_faces[0][ml] != e.link_faces[1][ml]:
		e[cl] = 1.0
bm.to_mesh(me)
bm.free()
mod = ob.modifiers.new('subd', 'SUBSURF')
mod.levels = levels
mod.render_levels = levels
mod.use_creases = True
bpy.context.view_layer.objects.active = ob
bpy.ops.object.modifier_apply(modifier='subd')
bm = bmesh.new()
bm.from_mesh(ob.data)
bmesh.ops.triangulate(bm, faces=bm.faces)
bm.normal_update()
ml = bm.faces.layers.int['part']
cls = [bm.faces.layers.float['c%d' % k] for k in range(4)]
bm.verts.index_update()
out = {"verts": [], "normals": [], "colors": [], "parts": [], "indices": []}
# Smooth normals within a part, split between parts (glass meets paint at
# a crisp edge): one vertex per (vertex, part).
vmap = {}
for f in bm.faces:
	p = f[ml]
	ids = []
	for vert in f.verts:
		key = (vert.index, p)
		if key not in vmap:
			ns = [lf.normal for lf in vert.link_faces if lf[ml] == p]
			n = sum(ns, ns[0].copy() * 0) if ns else vert.normal
			n = n.normalized() if n.length > 0 else vert.normal
			vmap[key] = len(out["verts"]) // 3
			out["verts"] += [vert.co.x, vert.co.y, vert.co.z]
			out["normals"] += [n.x, n.y, n.z]
		ids.append(vmap[key])
	out["indices"] += ids
	out["parts"].append(part_names[p])
	out["colors"] += [f[cls[0]], f[cls[1]], f[cls[2]], f[cls[3]]]
json.dump(out, open(dst, 'w'))
print('subdivided: %d cage faces -> %d triangles' % (made, len(out["indices"]) // 3))
