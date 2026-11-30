# The shared workshop for models built in Blender and read by TruckBuilder
# and Cargo (tools/blender/westerly_body.py, forklift_body.py, cargo_loads.py):
# shells lofted through hand-placed sections and subdivided with their
# sharp lines creased, and the parts laid on them (bevelled blocks,
# cylinders with round sides and flat ends, domes, ribbons, tubes swept
# along a path, flat lettering), written out as every triangle's corners,
# normals, colour, part and whether it's near-only small trim
# (CarBuilder.handmade_file reads it).
#
# Car space: x right, y up, the front toward -z, metres.
import json
import math
import os
import sys

sys.path.insert(0, os.environ.get('BPY_PATH', '/tmp/bpyenv/lib'))
import bpy  # bmesh is only importable once bpy is
import bmesh
from mathutils import Vector, Matrix

PARTS = ['paint', 'glass', 'satin', 'lens', 'chrome', 'rubber', 'steel']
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
MIRROR = (0.6, 0.64, 0.68, 1.0)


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


def facing(n):
	"""The rotation that turns a block's +z to n (its +y as near up as it goes)."""
	n = Vector(n).normalized()
	x = Vector((0, 1, 0)).cross(n)
	if x.length < 1e-4:
		x = Vector((1, 0, 0))
	x.normalize()
	y = n.cross(x).normalized()
	return Matrix((x, y, n)).transposed().to_euler()


def _frame(ax):
	ax = Vector(ax).normalized()
	u = ax.cross(Vector((0, 1, 0)) if abs(ax.y) < 0.9 else Vector((1, 0, 0))).normalized()
	return ax, u, ax.cross(u)


class Kit:
	"""One model: the shells (bodies) and the parts laid on them."""

	def __init__(self):
		bpy.ops.wm.read_factory_settings(use_empty=True)
		self.scene = bpy.context.scene
		self.bodies = [] # (object, inner(face centre) -> bool or None)
		self.parts = [] # (object, part, colour, smooth, near-only or None to decide by size)
		self.pre_n = {}

	# --- shells ------------------------------------------------------------------------

	def loft(self, name, zs, section, kind, sharp, cap0, cap1, cross_creases=(), levels=2, angle=2.5, inner=None):
		"""A shell lofted along z through half sections at each station z
		(section(z): [(x, y, tag), ...] from the underside's middle round to
		the top's middle, mirrored in x), its faces sorted by kind(z, segment)
		into (part, colour), the lines tagged sharp and the parts' edges
		creased, subdivided (levels) and its flat stretches merged (angle,
		degrees). inner(face centre): faces also drawn from inside, dark,
		near-only (a cab's roof and pillars)."""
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
			if cap is None:
				continue
			vs = [v for v, _ in grid[r]]
			if flip:
				vs = list(reversed(vs))
			f = bm.faces.new(vs)
			set_face(f, *cap)
			for i in range(np_):
				creases.append((grid[r][i][0], grid[r][(i + 1) % np_][0], 0.95))
		return self._finish(name, bm, part_l, creases, levels, angle, inner)

	def _finish(self, name, bm, part_l, creases, levels, angle, inner):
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
			if len(e.link_faces) == 1:
				e[cl] = 1.0
		me = bpy.data.meshes.new(name)
		bm.to_mesh(me)
		bm.free()
		o = bpy.data.objects.new(name, me)
		self.scene.collection.objects.link(o)
		bpy.context.view_layer.objects.active = o
		if levels > 0:
			sub = o.modifiers.new('s', 'SUBSURF')
			sub.levels = levels
			sub.render_levels = levels
			sub.use_creases = True
			bpy.ops.object.modifier_apply(modifier='s')
		for pn in PARTS:
			o.data.materials.append(bpy.data.materials.get(pn) or bpy.data.materials.new(pn))
		pa = o.data.attributes['part'].data
		for i, poly in enumerate(o.data.polygons):
			poly.material_index = pa[i].value
		for v in o.data.vertices:
			self.pre_n[(round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5))] = v.normal.copy()
		if angle > 0:
			dec = o.modifiers.new('d', 'DECIMATE')
			dec.delimit = {'MATERIAL'}
			dec.decimate_type = 'DISSOLVE'
			dec.angle_limit = math.radians(angle)
			dec.use_dissolve_boundaries = False
			bpy.ops.object.modifier_apply(modifier='d')
		self.bodies.append((o, inner))
		bpy.context.view_layer.update()
		return o

	def sweep(self, name, path, section, part, col, closed=False, levels=1, angle=4.0, sharp=(), caps=True, up=None):
		"""A shell swept along a path of points: section is [(across, up,
		tag), ...] round a closed outline (the whole way round, not mirrored),
		placed square to the path at each point. A rounded tube, a fender's
		arc, a guard's rails."""
		pts = [Vector(p) for p in path]
		bm = bmesh.new()
		part_l = bm.faces.layers.int.new('part')
		col_l = [bm.faces.layers.float.new('c%d' % k) for k in range(4)]
		rows = []
		n = len(pts)
		for i, p in enumerate(pts):
			if closed:
				t = (pts[(i + 1) % n] - pts[(i - 1) % n])
			else:
				t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
			t.normalize()
			u0 = Vector(up(i)) if up else Vector((0, 1, 0))
			if abs(u0.dot(t)) > 0.95:
				u0 = Vector((1, 0, 0))
			a = t.cross(u0).normalized() # across
			b = a.cross(t).normalized() # up, square to the path
			rows.append([(bm.verts.new(p + a * sx + b * sy), tag) for sx, sy, tag in section])
		m = len(section)
		creases = []
		for i in range(n if closed else n - 1):
			r0, r1 = rows[i], rows[(i + 1) % n]
			for k in range(m):
				f = bm.faces.new((r0[k][0], r0[(k + 1) % m][0], r1[(k + 1) % m][0], r1[k][0]))
				f[part_l] = PARTS.index(part)
				for c in range(4):
					f[col_l[c]] = col[c]
				if r0[k][1] in sharp:
					creases.append((r0[k][0], r1[k][0], 1.0))
		if caps and not closed:
			for r, flip in ((rows[0], False), (rows[-1], True)):
				vs = [v for v, _ in r]
				f = bm.faces.new(list(reversed(vs)) if flip else vs)
				f[part_l] = PARTS.index(part)
				for c in range(4):
					f[col_l[c]] = col[c]
				for k in range(m):
					creases.append((r[k][0], r[(k + 1) % m][0], 1.0))
		return self._finish(name, bm, part_l, creases, levels, angle, None)

	# --- rays onto the shells ----------------------------------------------------------

	def hit(self, origin, direction, objs=None):
		"""Where a ray first meets the shells (or objs): (point, normal), or
		the origin and the ray turned back if it misses."""
		best = None
		for o in objs or [b for b, _ in self.bodies]:
			ok, loc, nrm, _ = o.ray_cast(Vector(origin), Vector(direction).normalized(), distance=12.0)
			if ok and (best is None or (loc - Vector(origin)).length < (best[0] - Vector(origin)).length):
				best = (loc, nrm)
		return best if best else (Vector(origin), Vector(direction).normalized() * -1.0)

	def on_side(self, z, y, s=1.0, objs=None):
		return self.hit((s * 4.0, y, z), (-s, 0, 0), objs)

	def on_top(self, x, z, objs=None):
		return self.hit((x, 6.0, z), (0, -1, 0), objs)

	# --- parts -------------------------------------------------------------------------

	def _add(self, o, part, col, smooth, near):
		self.parts.append((o, part, col, smooth, near))
		return o

	def mesh_obj(self, name, build):
		bm2 = bmesh.new()
		build(bm2)
		me2 = bpy.data.meshes.new(name)
		bm2.to_mesh(me2)
		bm2.free()
		o2 = bpy.data.objects.new(name, me2)
		self.scene.collection.objects.link(o2)
		return o2

	def block(self, c, size, col, part, rot=(0, 0, 0), bevel=0.006, near=None, segs=1, smooth=False):
		"""A box, its edges chamfered (bevel, segs); smooth: shaded round
		over its bevels (a sack, a cushion)."""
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
		return self._add(o, part, col, smooth, near)

	def faces(self, quads, col, part, near=None):
		"""Many flat quads in one piece, each [corners, normal]: repeated
		surface detail (brick faces, labels), two triangles each."""
		def build(bm2):
			for pts, n in quads:
				f = bm2.faces.new([bm2.verts.new(p) for p in pts])
				f.normal_update()
				if f.normal.dot(Vector(n)) < 0:
					f.normal_flip()
		return self._add(self.mesh_obj('faces', build), part, col, False, near)

	def quad(self, pts, n, col, part, near=None):
		"""One flat face through the given corners, facing n."""
		def build(bm2):
			f = bm2.faces.new([bm2.verts.new(p) for p in pts])
			f.normal_update()
			if f.normal.dot(Vector(n)) < 0:
				f.normal_flip()
		return self._add(self.mesh_obj('quad', build), part, col, False, near)

	def cyl(self, a, b, r, col, part, segs=16, caps=(True, True), near=None, r1=None):
		"""A cylinder (or a cone, to r1) from a to b, its side shaded round and
		its ends flat (the side and the ends don't share corners)."""
		a, b = Vector(a), Vector(b)
		ax, u, v = _frame(b - a)
		r1 = r if r1 is None else r1

		def ring(c, rr):
			return [c + (u * math.cos(t) + v * math.sin(t)) * rr for t in (2 * math.pi * i / segs for i in range(segs))]

		def build(bm2):
			ra = [bm2.verts.new(p) for p in ring(a, r)]
			rb = [bm2.verts.new(p) for p in ring(b, r1)]
			for i in range(segs):
				j = (i + 1) % segs
				f = bm2.faces.new((ra[i], ra[j], rb[j], rb[i]))
				f.normal_update()
				mid = f.calc_center_median()
				out = mid - a - ax * ax.dot(mid - a)
				if f.normal.dot(out) < 0:
					f.normal_flip()
			for ends, c, o_, rr in ((caps[0], a, -ax, r), (caps[1], b, ax, r1)):
				if ends and rr > 0.0:
					f = bm2.faces.new([bm2.verts.new(p) for p in ring(c, rr)])
					f.normal_update()
					if f.normal.dot(o_) < 0:
						f.normal_flip()
		return self._add(self.mesh_obj('cyl', build), part, col, True, near)

	def dome(self, c, r, axis, col, part, segs=12, rings=4, near=None, squash=1.0):
		"""A half sphere on c, bulging along axis (squash: how far, as a share
		of r): a lamp's lens, a tank's end."""
		c = Vector(c)
		ax, u, v = _frame(axis)

		def build(bm2):
			rows = []
			for k in range(rings):
				p = (math.pi * 0.5) * k / rings
				rows.append([bm2.verts.new(c + ax * (math.sin(p) * r * squash) + (u * math.cos(t) + v * math.sin(t)) * math.cos(p) * r)
					for t in (2 * math.pi * i / segs for i in range(segs))])
			tip = bm2.verts.new(c + ax * r * squash)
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
		return self._add(self.mesh_obj('dome', build), part, col, True, near)

	def ribbon(self, points, half_h, lift, col, part, up_fn=None, near=None):
		"""A thin band laid along [(centre, normal), ...] on a shell."""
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
		return self._add(self.mesh_obj('ribbon', build), part, col, False, near)

	def words(self, text, c, rot, size, col, part, near=True):
		"""Flat lettering just off the paint (docs/models.md, rule 10); small
		trim (near-only) unless said otherwise."""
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
		return self._add(o, part, col, False, near)

	def tread(self, c, w, d, col=TREAD):
		"""A step: a plate with its grip slots (flat strips, near-only)."""
		self.block(c, (w, 0.02, d), col, 'chrome', bevel=0.004)
		n = max(2, int(w / 0.06))
		for i in range(n):
			x = c[0] - w * 0.5 + (i + 0.5) * w / n
			self.block((x, c[1] + 0.0105, c[2]), (0.018, 0.001, d - 0.04), STEEL, 'steel', bevel=0.0, near=True)

	# --- export ------------------------------------------------------------------------

	def export(self, path, extra=None, count=False, label='model'):
		out = {"verts": [], "normals": [], "colors": [], "parts": [], "indices": [], "near": [], "plate": [], "lamps": []}
		for o, inner in self.bodies:
			n0 = len(out["indices"])
			self._export_body(out, o, inner)
			if count:
				print('  %-10s %6d' % (o.name, (len(out["indices"]) - n0) // 3))
		tally = {}
		for o, part, col, smooth, near in self.parts:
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
						n = Vector((0, 0, 0))
						for lf in v.link_faces:
							if lf.normal.dot(f.normal) > 0.5:
								n += lf.normal
						n = n.normalized() if n.length > 0 else f.normal
					else:
						n = v.normal if part == 'paint' else f.normal
					out["verts"] += [v.co.x, v.co.y, v.co.z]
					out["normals"] += [n.x, n.y, n.z]
				out["indices"] += ids
				out["near"].append(1 if small else 0)
				out["parts"].append(part)
				out["colors"] += list(col)
			if count:
				k = (o.name.split('.')[0], part, 1 if small else 0)
				tally[k] = tally.get(k, 0) + len(bm.faces)
			bm.free()
		for k in sorted(tally, key=lambda k: -tally[k]):
			print('  %-10s %-7s near %d %6d' % (k[0], k[1], k[2], tally[k]))
		if extra:
			out.update(extra)
		for key_, places in (("verts", 4), ("normals", 3), ("colors", 3)):
			out[key_] = [round(v, places) for v in out[key_]]
		json.dump(out, open(path, 'w'), separators=(',', ':'))
		print(label + ': %d triangles, %d of them near-only' % (len(out["indices"]) // 3, sum(out["near"])))
		return out

	def _export_body(self, out, o, inner):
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
					pre = self.pre_n.get((round(v.co.x, 5), round(v.co.y, 5), round(v.co.z, 5)))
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
			# The walls and roof seen from inside, in dark trim (near only).
			if inner is not None and PARTS[p] != 'glass' and inner(f.calc_center_median()):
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
