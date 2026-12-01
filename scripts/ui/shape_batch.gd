class_name ShapeBatch
extends RefCounted
## Many small 2D shapes as one draw call. It takes the same calls as a
## CanvasItem (draw_circle, draw_colored_polygon, draw_rect, draw_line,
## draw_arc, draw_polyline, draw_string), so MapIcons can draw into either,
## and builds them into one mesh, in order, drawn by flush(). On a
## CanvasItem each shape is a draw call of its own: the minimap's icons
## (every street challenge on the rim, pointing the way), its arrow and rim
## were about 190 a frame, a fifth of Low's whole budget (Joe's overlay,
## Dec 2026). Text can't go in the mesh: draw_string draws what's gathered
## so far, then the text, so what's on top stays on top.
##
##   var b := ShapeBatch.new(canvas_item)   # in its draw callback:
##   b.begin()
##   b.draw_circle(...); MapIcons.draw(b, ...)
##   b.flush()
##
## Lines marked antialiased get a soft edge a pixel wide (alpha to nothing),
## as the CanvasItem's do.

const FEATHER := 1.0 ## px of soft edge on antialiased lines

var target: CanvasItem
var _verts := PackedVector2Array()
var _cols := PackedColorArray()
var _idx := PackedInt32Array()
## Meshes kept from frame to frame (one per flush in a frame), so nothing
## is allocated per frame once they exist.
var _meshes: Array[ArrayMesh] = []
var _used := 0


func _init(ci: CanvasItem) -> void:
	target = ci


## Start a frame's drawing (call at the top of the draw callback).
func begin() -> void:
	_used = 0
	_clear()


## Draw what's gathered as one mesh.
func flush() -> void:
	if _idx.is_empty():
		_clear()
		return
	if _used >= _meshes.size():
		_meshes.append(ArrayMesh.new())
	var mesh := _meshes[_used]
	_used += 1
	mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_COLOR] = _cols
	arrays[Mesh.ARRAY_INDEX] = _idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	target.draw_mesh(mesh, null)
	_clear()


func _clear() -> void:
	_verts = PackedVector2Array()
	_cols = PackedColorArray()
	_idx = PackedInt32Array()


# --- the CanvasItem calls ------------------------------------------------------------------------

func draw_circle(pos: Vector2, radius: float, color: Color, filled := true, width := -1.0, antialiased := false) -> void:
	var n := clampi(int(radius * 1.5) + 8, 10, 48)
	if not filled:
		draw_arc(pos, radius, 0.0, TAU, n + 1, color, width, antialiased)
		return
	var c := _verts.size()
	_add(pos, color)
	for i in n:
		_add(pos + Vector2.from_angle(TAU * i / n) * radius, color)
	for i in n:
		_idx.append_array([c, c + 1 + i, c + 1 + (i + 1) % n])


func draw_colored_polygon(points: PackedVector2Array, color: Color, _uvs := PackedVector2Array(), _texture: Texture2D = null) -> void:
	var tri := Geometry2D.triangulate_polygon(points)
	if tri.is_empty():
		return
	var base := _verts.size()
	for p in points:
		_add(p, color)
	for i in tri:
		_idx.append(base + i)


func draw_rect(rect: Rect2, color: Color, filled := true, width := -1.0, antialiased := false) -> void:
	var p := PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)])
	if filled:
		var b := _verts.size()
		for q in p:
			_add(q, color)
		_idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	else:
		p.append(p[0])
		draw_polyline(p, color, width, antialiased)


func draw_line(from: Vector2, to: Vector2, color: Color, width := -1.0, antialiased := false) -> void:
	draw_polyline(PackedVector2Array([from, to]), color, width, antialiased)


func draw_arc(center: Vector2, radius: float, start_angle: float, end_angle: float, point_count: int, color: Color, width := -1.0, antialiased := false) -> void:
	var pts := PackedVector2Array()
	point_count = maxi(point_count, 2)
	for i in point_count:
		pts.append(center + Vector2.from_angle(lerpf(start_angle, end_angle, float(i) / (point_count - 1))) * radius)
	draw_polyline(pts, color, width, antialiased)


## A strip along the points, joined at each corner by the average of the
## two sides' normals (as Godot's own polyline), a closed one where the
## last point is the first.
func draw_polyline(points: PackedVector2Array, color: Color, width := -1.0, antialiased := false) -> void:
	var n := points.size()
	if n < 2:
		return
	var hw := maxf(width, 1.0) * 0.5
	var closed := points[0].distance_to(points[n - 1]) < 0.001 and n > 2
	var normals := PackedVector2Array()
	normals.resize(n)
	for i in n:
		var prev := points[i - 1] if i > 0 else (points[n - 2] if closed else points[i])
		var next := points[i + 1] if i < n - 1 else (points[1] if closed else points[i])
		var d_in := (points[i] - prev).normalized()
		var d_out := (next - points[i]).normalized()
		var t := (d_in + d_out).normalized()
		if t == Vector2.ZERO:
			t = d_out if d_out != Vector2.ZERO else d_in
		var nrm := Vector2(-t.y, t.x)
		# Keep the strip its width round a corner (a miter, capped).
		var side := Vector2(-d_out.y, d_out.x) if d_out != Vector2.ZERO else Vector2(-d_in.y, d_in.x)
		var cos_half := absf(nrm.dot(side))
		normals[i] = nrm / maxf(cos_half, 0.5)
	var clear := Color(color, 0.0)
	var f := FEATHER if antialiased else 0.0
	var base := _verts.size()
	# Per point: the outer soft edge, the line's two edges, the other soft edge.
	for i in n:
		var p := points[i]
		var m := normals[i]
		_add(p + m * (hw + f), clear if f > 0.0 else color)
		_add(p + m * hw, color)
		_add(p - m * hw, color)
		_add(p - m * (hw + f), clear if f > 0.0 else color)
	for i in n - 1:
		var a := base + i * 4
		var b := a + 4
		_quad(a + 1, a + 2, b + 2, b + 1)
		if f > 0.0:
			_quad(a, a + 1, b + 1, b)
			_quad(a + 2, a + 3, b + 3, b + 2)


func draw_string(font: Font, pos: Vector2, text: String, alignment := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, font_size := 16, modulate := Color.WHITE) -> void:
	flush()
	target.draw_string(font, pos, text, alignment, width, font_size, modulate)


func _add(p: Vector2, c: Color) -> void:
	_verts.append(p)
	_cols.append(c)


func _quad(a: int, b: int, c: int, d: int) -> void:
	_idx.append_array([a, b, c, a, c, d])
