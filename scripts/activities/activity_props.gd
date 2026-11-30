class_name ActivityProps
extends RefCounted
## What the street challenges stand on in the town (docs/design.md section
## 8½): the speed display sign, the timber jump ramp, and the flag posts
## that mark a run's start, its checkpoints and its finish. Each mesh is
## built once, on the shared vertex-colour materials, with automatic LODs
## (docs/world_art.md W1, W2), and placed a few dozen times at most, so
## each placement is a plain MeshInstance3D with a draw distance from its
## size (WorldLod.limit). The words on them are Label3Ds in the sign face.
##
## Every mesh faces -Z (the drivers who read it come from -Z) and stands
## on y = 0.

const STEEL := Color(0.55, 0.57, 0.58)
const SIGN_WHITE := Color(0.95, 0.95, 0.93)
const SIGN_BLACK := Color(0.06, 0.06, 0.06)
const FLUO := Color(0.72, 0.9, 0.1) ## the school-zone yellow-green the town's display signs wear
const AMBER := Color(1.0, 0.62, 0.12) ## the display's lit digits
const PLYWOOD := Color(0.74, 0.6, 0.42)
const TIMBER := Color(0.5, 0.36, 0.22)
const HAZARD := Color(0.95, 0.75, 0.1)
const CHEQUER_DARK := Color(0.08, 0.08, 0.08)

## The speed display's box: its middle's height, and its size.
const DISPLAY_Y := 2.35
const DISPLAY_SIZE := Vector2(0.9, 0.55)
## The board over it ("YOUR SPEED").
const BOARD_Y := 2.95
const BOARD_SIZE := Vector2(0.9, 0.5)

## The ramp: its length along the run-up, width, and the lip's height.
const RAMP_LENGTH := 8.0
const RAMP_WIDTH := 3.2
const RAMP_LIP := 1.25

static var _meshes := {}
static var _lock := Mutex.new()


## The shared mesh of a kind ("speed_sign", "ramp", "flag_post"), built the
## first time it's asked for.
static func mesh(kind: String) -> ArrayMesh:
	_lock.lock()
	if not _meshes.has(kind):
		var m: ArrayMesh = null
		match kind:
			"speed_sign":
				m = _speed_sign()
			"ramp":
				m = _ramp()
			"flag_post":
				m = _flag_post()
		_meshes[kind] = ModelLod.finish(m) if m != null else null
	var out: ArrayMesh = _meshes[kind]
	_lock.unlock()
	return out


static func _kit() -> MeshKit:
	var kit := MeshKit.new()
	kit.use_color = true
	return kit


static func _col(kit: MeshKit, c: Color) -> void:
	kit.color = c.srgb_to_linear()


static func _box(kit: MeshKit, lo: Vector3, hi: Vector3) -> void:
	StreetClutter._cube(kit, (lo + hi) * 0.5, (hi - lo) * 0.5)


static func _commit(kit: MeshKit, roughness := 0.5) -> ArrayMesh:
	return kit.commit(null, Materials.get_shared().vertex_colour(0.5 if roughness < 0.65 else 0.85))


## A speed display on a steel post, the kind the town puts up outside
## schools: a white board with a fluorescent edge over a black box whose
## amber digits show your speed, a solar panel on top tilted south. Both
## faces read (a driver either way sees one).
static func _speed_sign() -> ArrayMesh:
	var kit := _kit()
	# The post, square steel, from the ground to the panel.
	_col(kit, STEEL)
	_box(kit, Vector3(-0.045, 0.0, -0.045), Vector3(0.045, 3.55, 0.045))
	# The board: a fluorescent frame round a white face, both sides.
	var bw := BOARD_SIZE.x * 0.5
	var bh := BOARD_SIZE.y * 0.5
	_col(kit, FLUO)
	_box(kit, Vector3(-bw - 0.04, BOARD_Y - bh - 0.04, -0.07), Vector3(bw + 0.04, BOARD_Y + bh + 0.04, 0.07))
	_col(kit, SIGN_WHITE)
	_faces(kit, bw, BOARD_Y - bh, BOARD_Y + bh, 0.071)
	# The display box: dark grey housing, black faces.
	var dw := DISPLAY_SIZE.x * 0.5
	var dh := DISPLAY_SIZE.y * 0.5
	_col(kit, Color(0.16, 0.17, 0.18))
	_box(kit, Vector3(-dw - 0.05, DISPLAY_Y - dh - 0.05, -0.12), Vector3(dw + 0.05, DISPLAY_Y + dh + 0.05, 0.12))
	_col(kit, SIGN_BLACK)
	_faces(kit, dw, DISPLAY_Y - dh, DISPLAY_Y + dh, 0.121)
	# The solar panel on a short arm, tilted.
	_col(kit, STEEL)
	_box(kit, Vector3(-0.03, 3.55, -0.03), Vector3(0.03, 3.7, 0.03))
	var pb := Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	var c := Vector3(0, 3.75, 0)
	var corners := [Vector3(-0.32, 0, -0.22), Vector3(-0.32, 0, 0.22), Vector3(0.32, 0, 0.22), Vector3(0.32, 0, -0.22)]
	var p: Array[Vector3] = []
	for q: Vector3 in corners:
		p.append(c + pb * q)
	var n := pb * Vector3.UP
	_col(kit, Color(0.1, 0.14, 0.22))
	kit.quad(p[0], p[1], p[2], p[3], n)
	_col(kit, STEEL)
	kit.quad(p[3], p[2], p[1], p[0], -n)
	return _commit(kit)


## A flat face each side (z = +-z), `hw` either side of the middle, from
## y0 to y1.
static func _faces(kit: MeshKit, hw: float, y0: float, y1: float, z: float) -> void:
	kit.quad(Vector3(-hw, y0, z), Vector3(-hw, y1, z), Vector3(hw, y1, z), Vector3(hw, y0, z), Vector3.BACK)
	kit.quad(Vector3(hw, y0, -z), Vector3(hw, y1, -z), Vector3(-hw, y1, -z), Vector3(-hw, y0, -z), Vector3.FORWARD)


## A timber jump ramp, the parkade roof's kind on the ground: a plywood
## deck curving up from the toe (at z = 0) to a striped lip board at
## z = -RAMP_LENGTH, on timber posts. Faces -Z: you drive up it toward -Z.
static func _ramp() -> ArrayMesh:
	var kit := _kit()
	var hw := RAMP_WIDTH * 0.5
	var steps := 10
	var dn := Vector3(0, -0.06, 0)
	for k in steps:
		var d0 := RAMP_LENGTH * k / steps
		var d1 := RAMP_LENGTH * (k + 1) / steps
		var h0 := ramp_height(d0)
		var h1 := ramp_height(d1)
		var a := Vector3(-hw, h0, -d0)
		var b := Vector3(-hw, h1, -d1)
		var c := Vector3(hw, h1, -d1)
		var d := Vector3(hw, h0, -d0)
		var nrm := (b - a).cross(d - a).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		_col(kit, PLYWOOD.darkened(0.06 * float((k * 7) % 3)))
		kit.quad(a, b, c, d, nrm)
		_col(kit, PLYWOOD.darkened(0.25))
		kit.quad(d + dn, c + dn, b + dn, a + dn, -nrm)
		kit.quad(a + dn, b + dn, b, a, Vector3.LEFT)
		kit.quad(d, c, c + dn, d + dn, Vector3.RIGHT)
	# The lip board, striped hazard and timber.
	var lip := ramp_height(RAMP_LENGTH)
	var stripes := 6
	for k in stripes:
		var w0 := lerpf(-hw, hw, float(k) / stripes)
		var w1 := lerpf(-hw, hw, float(k + 1) / stripes)
		_col(kit, HAZARD if k % 2 == 0 else SIGN_BLACK)
		kit.quad(Vector3(w0, lip - 0.3, -RAMP_LENGTH), Vector3(w0, lip, -RAMP_LENGTH), Vector3(w1, lip, -RAMP_LENGTH), Vector3(w1, lip - 0.3, -RAMP_LENGTH), Vector3.FORWARD)
	# Posts and cross-bearers under the deck.
	_col(kit, TIMBER)
	for d: float in [1.6, 3.6, 5.6, 7.7]:
		var top := ramp_height(d) - 0.08
		if top < 0.2:
			continue
		_box(kit, Vector3(-hw, top - 0.14, -d - 0.07), Vector3(hw, top, -d + 0.07))
		for w: float in [-hw + 0.12, hw - 0.12]:
			_box(kit, Vector3(w - 0.07, 0.0, -d - 0.07), Vector3(w + 0.07, top - 0.14, -d + 0.07))
	# A runner along each side, post to post, and the yellow line on the
	# ground to line up on.
	for w: float in [-hw + 0.12, hw - 0.12]:
		_box(kit, Vector3(w - 0.04, 0.0, -RAMP_LENGTH), Vector3(w + 0.04, 0.12, -1.4))
	_col(kit, HAZARD)
	kit.quad(Vector3(-0.08, 0.015, 12.0), Vector3(-0.08, 0.015, 0.4), Vector3(0.08, 0.015, 0.4), Vector3(0.08, 0.015, 12.0), Vector3.UP)
	return _commit(kit, 0.85)


## The deck's height `d` metres up the ramp from the toe.
static func ramp_height(d: float) -> float:
	var t := clampf(d / RAMP_LENGTH, 0.0, 1.0)
	return RAMP_LIP * (0.35 * t + 0.65 * t * t)


## The ramp's solid shape: the wedge under its deck (a car hitting its side
## stops; one driving up it rides the deck).
static func ramp_shape() -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	var hw := RAMP_WIDTH * 0.5
	for k in 9:
		var d := RAMP_LENGTH * k / 8.0
		var h := ramp_height(d)
		for w: float in [-hw, hw]:
			pts.append(Vector3(w, h, -d))
			pts.append(Vector3(w, 0.0, -d))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	return shape


## A tall post with a chequered flag on it, at each side of a run's start,
## its checkpoints and its finish. The flag hangs toward +X (into the road
## when the post stands on the right-hand curb).
static func _flag_post() -> ArrayMesh:
	var kit := _kit()
	_col(kit, SIGN_WHITE)
	_box(kit, Vector3(-0.04, 0.0, -0.04), Vector3(0.04, 4.2, 0.04))
	# A sandbagged foot, as a portable post has.
	_col(kit, Color(0.2, 0.22, 0.2))
	_box(kit, Vector3(-0.3, 0.0, -0.3), Vector3(0.3, 0.14, 0.3))
	# The flag: 4 x 3 squares, 0.9 x 0.68 m, both faces.
	var sq := 0.225
	for i in 4:
		for j in 3:
			_col(kit, CHEQUER_DARK if (i + j) % 2 == 0 else SIGN_WHITE)
			var x0 := 0.05 + i * sq
			var y0 := 4.15 - (j + 1) * sq
			var a := Vector3(x0, y0, 0.0)
			var b := Vector3(x0, y0 + sq, 0.0)
			var c := Vector3(x0 + sq, y0 + sq, 0.0)
			var d := Vector3(x0 + sq, y0, 0.0)
			kit.quad(a, b, c, d, Vector3.BACK)
			kit.quad(d, c, b, a, Vector3.FORWARD)
	return _commit(kit)


## Places one of `kind` at `xform` under `parent`: its mesh with a draw
## distance from its size, no shadow for the small ones.
static func place(parent: Node3D, kind: String, xform: Transform3D, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name if node_name != "" else kind
	mi.mesh = mesh(kind)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "ramp" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_transform = xform
	WorldLod.limit(mi, -1.0, 260.0)
	return mi


## A line of words in the sign face at `at` in `parent`'s space, sized to
## fit `box` (metres), read from -Z (the front), or from +Z with `back`.
static func words(parent: Node3D, text: String, at: Vector3, box: Vector2, colour: Color, back := false) -> Label3D:
	var lines := text.split("\n")
	var longest := 1
	for l in lines:
		longest = maxi(longest, l.length())
	var font := 64
	var label := Label3D.new()
	label.text = text
	label.font = PlacedSigns.SIGN_FONT
	label.font_size = font
	label.pixel_size = minf(box.x / (longest * font * 0.66), box.y / (lines.size() * font * 1.15))
	label.outline_size = 0
	label.modulate = colour
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.visibility_range_end = 140.0
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.position = at
	if not back:
		label.rotation.y = PI # a Label3D reads from +Z
	parent.add_child(label)
	return label
