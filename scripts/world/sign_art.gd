class_name SignArt
extends RefCounted
## The town's painted signs: road signs with a line on the tab plate,
## notices, letter boards, chalkboards, farm signs, lawn signs, real estate
## signs, gas prices, posters. Each is a picture in textures/signs/art/
## (drawn by tools/make_sign_art.py) and an entry in data/sign_art.json
## saying how big its face is, how high it stands and what it stands on.
## A sign=art point (tag "art": the sign's id) is one; SignSpots puts them
## round town, and the map editor can place one by hand.
##
## The pictures are packed onto a few sheets by kind (road, boards, gas,
## street, yards), one material each, shared by every sign on it and let
## go with the last one (like Ads), so a busy street's signs cost a few
## materials, not one apiece (docs/world_art.md W2). A whole sign is one
## mesh and one draw call: the face (both faces, for a sign read from both
## ways), and its posts, frame or stakes drawn from the sheet's white
## square and coloured per vertex (shaders/sign_art.gdshader). Faces cast
## no shadow (flat plates, W6); tall posts cast theirs from a plain stand-in.

const DIR := "res://textures/signs/art/"
const CATALOGUE := "res://data/sign_art.json"
const SHADER := preload("res://shaders/sign_art.gdshader")

const STEEL := Color(0.6, 0.62, 0.63)
const STEEL_BACK := Color(0.66, 0.67, 0.68) ## the grey back of a road sign
const WOOD := Color(0.6, 0.46, 0.3)
const WOOD_BACK := Color(0.74, 0.62, 0.45)
const WHITE := Color(0.93, 0.93, 0.9)
const DARK := Color(0.24, 0.26, 0.27)
const WIRE := Color(0.45, 0.47, 0.48)

static var _cat: Dictionary = {}
static var _by_where: Dictionary = {}
static var _cat_lock := Mutex.new()
## id -> WeakRef to its material (see Ads._mats).
static var _mats: Dictionary = {}
static var _mats_lock := Mutex.new()


## Every sign: id -> its entry in data/sign_art.json.
static func catalogue() -> Dictionary:
	_cat_lock.lock()
	if _cat.is_empty():
		var f := FileAccess.open(CATALOGUE, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		if parsed is Dictionary:
			for id: String in parsed:
				if not id.begins_with("_"):
					_cat[id] = parsed[id]
					for w: Variant in (parsed[id] as Dictionary).get("where", []):
						# A PackedStringArray is copied out of the dictionary:
						# add to the copy and put it back.
						var list: PackedStringArray = _by_where.get(str(w), PackedStringArray())
						list.append(id)
						_by_where[str(w)] = list
	_cat_lock.unlock()
	return _cat


static func has(id: String) -> bool:
	return catalogue().has(id)


## The signs that go in a kind of spot ("road", "lawn", "brand:Wants"...).
static func ids_for(where: String) -> PackedStringArray:
	catalogue()
	return _by_where.get(where, PackedStringArray())


static func mount(id: String) -> String:
	return str((catalogue().get(id, {}) as Dictionary).get("mount", ""))


## The shared material for a sheet of signs. Hold on to it while it's in
## use (a mesh's material): the cache only knows of it while something does.
static func material(page: String) -> ShaderMaterial:
	_mats_lock.lock()
	var out: ShaderMaterial = null
	if _mats.has(page):
		out = (_mats[page] as WeakRef).get_ref() as ShaderMaterial
	if out == null:
		out = ShaderMaterial.new()
		out.shader = SHADER
		out.set_shader_parameter("art", load(DIR + page + ".png"))
		_mats[page] = weakref(out)
	_mats_lock.unlock()
	return out


## Builds sign `id` into `holder` (its feet at the holder's origin, its
## face looking down +Z). A server gets only what's solid.
static func build(holder: Node3D, id: String) -> void:
	var e: Dictionary = catalogue().get(id, {})
	if e.is_empty():
		return
	var b := _Build.new(e)
	var server := ChunkBuilder.server_build()
	var w: float = b.w
	var h: float = b.h
	var base: float = b.base
	match str(e.get("mount", "post")):
		"post":
			var two := w > 1.3
			for x: float in ([-w * 0.3, w * 0.3] if two else [0.0]):
				b.pole(Vector3(x, 0, 0), 0.035, base + h * 0.9, STEEL, 8)
			b.face(0.045, true, STEEL_BACK)
		"post2":
			var r := 0.05 if w < 2.0 else 0.07
			for x: float in [-w * 0.32, w * 0.32]:
				b.pole(Vector3(x, 0, 0), r, base + h * 0.92, STEEL, 8)
			b.face(r + 0.02, true, STEEL_BACK)
		"wood2":
			for x: float in [-w * 0.34, w * 0.34]:
				b.post(Vector3(x, 0, 0), Vector2(0.09, 0.09), base + h - 0.04, WOOD)
			b.face(0.055, true, WOOD_BACK)
		"lawn":
			for x: float in [-w * 0.3, w * 0.3]:
				b.pole(Vector3(x, 0, 0), 0.005, base + h * 0.6, WIRE, 4, false)
			b.face(0.006, false)
			b.face(-0.006, false, Color.WHITE, true)
		"realty":
			var top := base + h + 0.3
			var px := -w * 0.5 - 0.14
			b.post(Vector3(px, 0, 0), Vector2(0.075, 0.075), top, WHITE)
			b.box(Vector3((px + w * 0.5 + 0.06) * 0.5, top - 0.06, 0), Vector3(w * 0.5 + 0.06 - px, 0.06, 0.06), WHITE)
			for x: float in [-w * 0.36, w * 0.36]:
				b.box(Vector3(x, base + h + 0.12, 0), Vector3(0.012, 0.3, 0.012), DARK)
			b.face(0.006, false)
			b.face(-0.006, false, Color.WHITE, true)
		"aframe":
			var lean := 0.2
			b.face_lean(lean)
			b.solid_box(Vector3(0, h * 0.45, 0), Vector3(w * 0.9, h * 0.9, lean * 2.0))
		"cabinet":
			var frame := Color(0.36, 0.32, 0.28)
			b.post(Vector3(0, 0, 0), Vector2(0.2, 0.2), base + 0.05, frame)
			b.box(Vector3(0, base + h * 0.5, 0), Vector3(w * 0.97, h * 0.96, 0.22), frame, true)
			b.face(0.112, false)
			b.face(-0.112, false, Color.WHITE, true)
		"pylon":
			b.post(Vector3(0, 0, 0), Vector2(0.22, 0.22), base + 0.05, DARK)
			b.box(Vector3(0, base + h * 0.5, 0), Vector3(w * 0.97, h * 0.97, 0.28), DARK, true)
			b.face(0.142, false)
			b.face(-0.142, false, Color.WHITE, true)
		"banner2":
			for x: float in [-w * 0.5 - 0.04, w * 0.5 + 0.04]:
				b.pole(Vector3(x, 0, 0), 0.035, base + h + 0.05, STEEL, 8)
			b.face(0.004, false)
			b.face(-0.004, false, Color.WHITE, true)
		_: # "wall": flat on a wall or a window, read from the front only
			b.face(0.02, false)
	if not server and not b.kit.is_empty():
		var mi := MeshInstance3D.new()
		mi.name = "Sign_" + id
		mi.mesh = b.kit.commit_indexed(null, material(str(e.get("page", ""))))
		# Drawn as far as its whole height tells (a road sign's post reads
		# a long way off; a lawn sign is gone by 60 m).
		WorldLod.limit(mi, maxf(maxf(w, h), base + h), PlacedSigns.DRAW_DISTANCE)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		if not b.shadow.is_empty() and base + h > 1.5:
			ShadowProxy.attach(mi, b.shadow.commit_indexed(null, Materials.get_shared().shadow_caster()))
	if b.body != null:
		holder.add_child(b.body)


## One sign's mesh being made: the kit drawn with its picture, the plain
## stand-in for its shadow, its collision.
class _Build:
	var kit := MeshKit.new()
	var shadow := MeshKit.new()
	var body: StaticBody3D
	var w: float
	var h: float
	var base: float
	var uv: Rect2 ## the face on its sheet
	var patch: Vector2 ## the sheet's white square

	func _init(e: Dictionary) -> void:
		kit.use_color = true
		w = float(e.get("w", 1.0))
		h = float(e.get("h", 1.0))
		base = float(e.get("base", 0.0))
		var r: Array = e.get("uv", [0.0, 0.0, 1.0, 1.0])
		uv = Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))
		var wh: Array = e.get("white", [0.0, 0.0])
		patch = Vector2(float(wh[0]), float(wh[1]))

	## The face, `z` in front of the holder's origin: looking down +Z, or
	## down -Z (the second face of a two-sided sign) with `back`. A one-sided
	## face's back is `back_col`.
	func face(z: float, one_sided: bool, back_col := Color.WHITE, back := false) -> void:
		kit.color = Color(back_col.srgb_to_linear(), 0.0) if one_sided else Color(1, 1, 1, 0)
		var bl := Vector3(-w * 0.5, base, z)
		var br := Vector3(w * 0.5, base, z)
		var tr := Vector3(w * 0.5, base + h, z)
		var tl := Vector3(-w * 0.5, base + h, z)
		var u0 := uv.position.x
		var u1 := uv.end.x
		var v0 := uv.position.y
		var v1 := uv.end.y
		if back:
			# Seen from behind, left and right swap: the picture runs the other way.
			kit.quad(br, bl, tl, tr, Vector3.FORWARD, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0))
		else:
			kit.quad(bl, br, tr, tl, Vector3.BACK, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0))

	## A sandwich board: the face leaning back from its foot `lean` metres
	## out to the top over the middle, and again on the far side.
	func face_lean(lean: float) -> void:
		kit.color = Color(1, 1, 1, 0)
		var n := Vector3(0, lean, h).normalized()
		var a := Vector2(uv.position.x, uv.end.y)
		var b := uv.end
		var c := Vector2(uv.end.x, uv.position.y)
		var dd := uv.position
		kit.quad(Vector3(-w * 0.5, 0, lean), Vector3(w * 0.5, 0, lean), Vector3(w * 0.5, h, 0.01), Vector3(-w * 0.5, h, 0.01), n, a, b, c, dd)
		kit.quad(Vector3(w * 0.5, 0, -lean), Vector3(-w * 0.5, 0, -lean), Vector3(-w * 0.5, h, -0.01), Vector3(w * 0.5, h, -0.01), Vector3(n.x, n.y, -n.z), a, b, c, dd)

	## A round pole from the ground to `top`, solid unless `solid` is false.
	func pole(at: Vector3, r: float, top: float, col: Color, sides: int, solid := true) -> void:
		kit.color = Color(col.srgb_to_linear(), 1.0)
		for k in sides:
			var a0 := TAU * k / sides
			var a1 := TAU * (k + 1) / sides
			var p0 := at + Vector3(cos(a0), 0, sin(a0)) * r
			var p1 := at + Vector3(cos(a1), 0, sin(a1)) * r
			var out := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
			for k2: MeshKit in [kit, shadow]:
				k2.quad(p0 + Vector3(0, -0.3, 0), p1 + Vector3(0, -0.3, 0), p1 + Vector3(0, top, 0), p0 + Vector3(0, top, 0), out,
					patch, patch, patch, patch)
			kit.tri(at + Vector3(0, top, 0), p0 + Vector3(0, top, 0), p1 + Vector3(0, top, 0), Vector3.UP, patch, patch, patch)
		if solid:
			solid_box(at + Vector3(0, top * 0.5, 0), Vector3(maxf(r * 2.0, 0.12), top, maxf(r * 2.0, 0.12)))

	## A square post from the ground to `top`, solid.
	func post(at: Vector3, size: Vector2, top: float, col: Color) -> void:
		box(at + Vector3(0, (top - 0.3) * 0.5, 0), Vector3(size.x, top + 0.3, size.y), col, true)
		solid_box(at + Vector3(0, top * 0.5, 0), Vector3(maxf(size.x, 0.12), top, maxf(size.y, 0.12)))

	## A box of `size` centred on `at`, in `col`; in the shadow stand-in too
	## with `casts`.
	func box(at: Vector3, size: Vector3, col: Color, casts := false) -> void:
		kit.color = Color(col.srgb_to_linear(), 1.0)
		var hs := size * 0.5
		for axis in 3:
			for sgn: float in [1.0, -1.0]:
				var n := Vector3.ZERO
				n[axis] = sgn
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				var v := Vector3.ZERO
				v[(axis + 2) % 3] = 1.0
				var c := at + n * hs[axis]
				var du := u * hs[(axis + 1) % 3]
				var dv := v * hs[(axis + 2) % 3]
				for k2: MeshKit in ([kit, shadow] if casts else [kit]):
					k2.quad(c - du - dv, c + du - dv, c + du + dv, c - du + dv, n, patch, patch, patch, patch)

	func solid_box(at: Vector3, size: Vector3) -> void:
		if body == null:
			body = StaticBody3D.new()
			body.collision_layer = Layers.SOLID
			body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.position = at
		body.add_child(cs)
