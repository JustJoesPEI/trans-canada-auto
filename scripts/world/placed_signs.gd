class_name PlacedSigns
extends RefCounted
## Signs placed in the map editor: points of type "sign=<kind>" in a chunk.
## "direction" is the compass bearing the sign's face looks toward (where
## the drivers who read it come from), "text" what it says ("|" or a new
## line starts another line), and for the ones you design yourself
## "colour", "text_colour", "width", "height" and "lift"; a billboard can
## show advertising artwork instead, named by "ad" (see Ads), and takes
## turns with others: the rest of its brand's, or the "ads" list ("a|b|c"). Built by
## StreetProps in full-detail chunks; posts are solid.
##
## Road signs: speed_limit, stop, yield, no_parking, one_way, do_not_enter,
## school_zone, pedestrian, parking, street_name, custom.
## Business signs: pylon (a tall pole sign; height1 sets its top panel,
## and up to 11 more hang under it with text2, colour2, text_colour2,
## height2, then text3...),
## monument (a low sign on a base), wall_sign (flat on a wall, no post),
## billboard.

const KINDS := ["speed_limit", "stop", "yield", "no_parking", "one_way", "do_not_enter",
	"school_zone", "pedestrian", "parking", "street_name", "custom",
	"pylon", "monument", "wall_sign", "billboard", "sandwich_board"]
## Default text for the kinds that have some.
const DEFAULT_TEXT := {"speed_limit": "50", "stop": "STOP", "street_name": "Street Name", "custom": "SIGN",
	"pylon": "BUSINESS", "monument": "BUSINESS", "wall_sign": "BUSINESS", "billboard": "YOUR AD HERE"}
## Signs are drawn this close (metres).
const DRAW_DISTANCE := 260.0

const WHITE := Color(0.95, 0.95, 0.93)
const BLACK := Color(0.05, 0.05, 0.05)
const RED := Color(0.75, 0.08, 0.07)
const FLUO := Color(0.72, 0.9, 0.1) ## fluorescent yellow-green school and crossing signs
const BLUE := Color(0.08, 0.27, 0.6)
const GREEN := Color(0.08, 0.36, 0.2)
const STEEL := Color(0.55, 0.57, 0.58)

static var _xwalk_mat: StandardMaterial3D


## Shared things made on the main thread before any chunk is built
## (called from StreetProps.prepare).
static func prepare() -> void:
	_measure_face()
	if _xwalk_mat == null:
		# The same picture and material as the crosswalk signs on the
		# overhead spans (docs/world_art.md W2: no second copy).
		if StreetProps._xwalk_side != null and StreetProps._xwalk_side.material is StandardMaterial3D:
			_xwalk_mat = StreetProps._xwalk_side.material
		else:
			_xwalk_mat = StreetProps._sign_material("res://textures/signs/crosswalk_side.png")

## The sign face's advance for each character at TEXT_SIZE (px), and its
## line height: measured once here on the main thread, so signs built on
## the chunk workers only add numbers up (the font's own shaping isn't
## safe to call from several threads at once: it crashed the game).
const TEXT_SIZE := 64
static var _advance: Dictionary = {}
static var _line_height := 0.0


static func _measure_face() -> void:
	if not _advance.is_empty():
		return
	for c in range(32, 383):
		_advance[c] = SIGN_FONT.get_char_size(c, TEXT_SIZE).x
	for c: int in [0x2019, 0x2018, 0x201C, 0x201D, 0x2013, 0x2014, 0x00B7, 0x2022, 0x2026]:
		_advance[c] = SIGN_FONT.get_char_size(c, TEXT_SIZE).x
	_line_height = SIGN_FONT.get_height(TEXT_SIZE)


## How wide `line` is in the sign face at TEXT_SIZE (px), from the table.
static func _line_width(line: String) -> float:
	var w := 0.0
	var fallback := float(_advance.get(77, TEXT_SIZE * 0.8)) # an "M" for anything not in the table
	for i in line.length():
		w += float(_advance.get(line.unicode_at(i), fallback))
	return w


var props: StreetProps
## The sign being built: its posts, boards and symbols, coloured per vertex
## so every placed sign shares one material and is one mesh
## (docs/world_art.md, W2 and W5). Text stays as Label3Ds.
var _kit: MeshKit


func _init(owner: StreetProps) -> void:
	props = owner


func build(root: Node3D) -> void:
	for p in props.chunk.points:
		if p.type.begins_with("sign="):
			var kind := p.type.substr(5)
			if kind in KINDS:
				root.add_child(_sign(kind, p))


func _sign(kind: String, p: StreetData.MapPoint) -> Node3D:
	var t := p.tags
	var text := str(t.get("text", DEFAULT_TEXT.get(kind, ""))).replace(" | ", "\n").replace("|", "\n").replace("\\n", "\n")
	var bg := Color.from_string(str(t.get("colour", "")), Color(0, 0, 0, 0))
	var fg := Color.from_string(str(t.get("text_colour", "")), Color(0, 0, 0, 0))
	var d := deg_to_rad(str(t.get("direction", "0")).to_float())
	var holder := Node3D.new()
	holder.name = "Sign_" + kind
	var lift := str(t.get("lift", "0")).to_float()
	holder.position = props.terrain.at(p.pos, lift)
	holder.rotation.y = StreetProps.yaw_facing(Vector2(sin(d), -cos(d)))
	_kit = MeshKit.new()
	_kit.use_color = true
	var w := str(t.get("width", "0")).to_float()
	var h := str(t.get("height", "0")).to_float()
	match kind:
		"speed_limit":
			_post(holder, 2.6, 0.04)
			_box(holder, Vector3(0.62, 0.78, 0.02), Vector3(0, 2.2, 0.05), BLACK)
			_box(holder, Vector3(0.58, 0.74, 0.03), Vector3(0, 2.2, 0.05), WHITE)
			_text(holder, "MAXIMUM", Vector3(0, 2.45, 0.07), Vector2(0.5, 0.14), BLACK, false)
			_text(holder, text, Vector3(0, 2.15, 0.07), Vector2(0.5, 0.42), BLACK, false)
		"stop":
			_post(holder, 2.4, 0.04)
			_disc(holder, 0.38, 8, Vector3(0, 2.15, 0.05), RED, PI / 8.0)
			_text(holder, text, Vector3(0, 2.15, 0.075), Vector2(0.55, 0.22), WHITE, false)
		"yield":
			_post(holder, 2.3, 0.04)
			_disc(holder, 0.5, 3, Vector3(0, 2.05, 0.05), RED, 0.0)
			_disc(holder, 0.3, 3, Vector3(0, 2.07, 0.07), WHITE, 0.0)
		"no_parking":
			_post(holder, 2.4, 0.04)
			_box(holder, Vector3(0.45, 0.6, 0.03), Vector3(0, 2.1, 0.05), WHITE)
			_ring(holder, 0.19, Vector3(0, 2.15, 0.07), RED)
			_text(holder, "P", Vector3(0, 2.15, 0.072), Vector2(0.25, 0.25), BLACK, false)
			_bar(holder, Vector3(0, 2.15, 0.08), 0.38, 0.035, -PI / 4.0, RED)
			_text(holder, text if text != "" else "", Vector3(0, 1.88, 0.07), Vector2(0.4, 0.1), RED, false)
		"one_way":
			_post(holder, 2.8, 0.04)
			_box(holder, Vector3(0.9, 0.3, 0.02), Vector3(0, 2.5, 0.05), BLACK)
			# A white arrow pointing right (as seen by the driver).
			_bar(holder, Vector3(-0.08, 2.5, 0.065), 0.55, 0.07, 0.0, WHITE)
			_disc(holder, 0.12, 3, Vector3(0.27, 2.5, 0.065), WHITE, PI / 2.0)
			_text(holder, "ONE WAY", Vector3(-0.04, 2.5, 0.08), Vector2(0.4, 0.075), BLACK, false)
		"do_not_enter":
			_post(holder, 2.4, 0.04)
			_disc(holder, 0.32, 24, Vector3(0, 2.1, 0.05), RED, 0.0)
			_bar(holder, Vector3(0, 2.1, 0.07), 0.46, 0.1, 0.0, WHITE)
		"school_zone":
			_post(holder, 2.6, 0.04)
			_disc(holder, 0.42, 5, Vector3(0, 2.15, 0.05), FLUO, PI)
			_text(holder, text if text != "" else "SCHOOL", Vector3(0, 2.1, 0.08), Vector2(0.55, 0.15), BLACK, false)
		"pedestrian":
			_post(holder, 2.6, 0.04)
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.6, 0.6)
			qm.material = _xwalk_mat
			q.mesh = qm
			q.position = Vector3(0, 2.2, 0.06)
			q.visibility_range_end = DRAW_DISTANCE
			holder.add_child(q)
		"parking":
			_post(holder, 2.4, 0.04)
			_box(holder, Vector3(0.45, 0.6, 0.03), Vector3(0, 2.1, 0.05), BLUE)
			_text(holder, text if text != "" else "P", Vector3(0, 2.1, 0.07), Vector2(0.35, 0.4), WHITE, false)
		"street_name":
			_post(holder, 2.9, 0.045)
			_box(holder, Vector3(1.6, 0.3, 0.025), Vector3(0.75, 2.7, 0), GREEN)
			_text(holder, text, Vector3(0.75, 2.7, 0.016), Vector2(1.45, 0.2), WHITE, true, 0.016)
		"custom":
			var cw := w if w > 0.0 else 0.9
			var ch := h if h > 0.0 else 0.6
			var top := 2.0 + ch
			if cw > 2.0:
				# A big board (a development or a business sign) stands on two
				# square posts with a frame in its lettering colour round it,
				# as a sign shop builds them.
				for sx: float in [-0.36, 0.36]:
					_post(holder, top, 0.06, Color(0.32, 0.27, 0.22), true, Vector3(cw * sx, 0, 0))
				_box(holder, Vector3(cw + 0.12, ch + 0.12, 0.03), Vector3(0, top - ch * 0.5, 0.04), fg if fg.a > 0.0 else BLACK)
			else:
				_post(holder, top, 0.045)
			_box(holder, Vector3(cw, ch, 0.03), Vector3(0, top - ch * 0.5, 0.05), bg if bg.a > 0.0 else WHITE)
			_text(holder, text, Vector3(0, top - ch * 0.5, 0.07), Vector2(cw * 0.9, ch * 0.8), fg if fg.a > 0.0 else BLACK, false)
		"pylon":
			var ph := h if h > 0.0 else 7.0
			var pw := w if w > 0.0 else 2.6
			var cab := maxf(0.2, str(t.get("height1", str(pw * 0.6))).to_float())
			# More panels hang under the first: text2, colour2, text_colour2,
			# height2 (metres), then text3... up to text12 (a plaza sign
			# listing its stores). height1 sets the top panel's height.
			var panels := [[text, bg if bg.a > 0.0 else RED, fg if fg.a > 0.0 else WHITE, cab]]
			for k in range(2, 13):
				if not t.has("text%d" % k):
					break
				panels.append([str(t["text%d" % k]).replace(" | ", "\n").replace("|", "\n").replace("\\n", "\n"),
					Color.from_string(str(t.get("colour%d" % k, "")), WHITE),
					Color.from_string(str(t.get("text_colour%d" % k, "")), BLACK),
					maxf(0.2, str(t.get("height%d" % k, str(pw * 0.3))).to_float())])
			var below := 0.0
			for pnl: Array in panels:
				below += float(pnl[3])
			_post(holder, ph - below, 0.2, STEEL, true)
			var y := ph
			for pnl: Array in panels:
				var pnh: float = pnl[3]
				_box(holder, Vector3(pw, pnh, 0.45), Vector3(0, y - pnh * 0.5, 0), pnl[1] as Color)
				if str(pnl[0]) != "":
					_text(holder, str(pnl[0]), Vector3(0, y - pnh * 0.5, 0.23), Vector2(pw * 0.88, pnh * 0.75), pnl[2] as Color, true, 0.23)
				y -= pnh
		"monument":
			var mw := w if w > 0.0 else 2.6
			var mh := h if h > 0.0 else 1.3
			_box(holder, Vector3(mw + 0.3, 0.35, 0.7), Vector3(0, 0.1, 0), Color(0.55, 0.52, 0.48), true)
			_box(holder, Vector3(mw, mh, 0.4), Vector3(0, 0.27 + mh * 0.5, 0), bg if bg.a > 0.0 else Color(0.25, 0.27, 0.3), true)
			_text(holder, text, Vector3(0, 0.27 + mh * 0.5, 0.21), Vector2(mw * 0.88, mh * 0.75), fg if fg.a > 0.0 else WHITE, true, 0.21)
		"sandwich_board":
			# The A-frame chalkboard outside a café, its words on the front.
			var board := MeshInstance3D.new()
			board.mesh = PlacedProps._meshes.get("sandwich_board")
			board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # a metre high: no shadow worth drawing
			WorldLod.limit(board, 1.0)
			holder.add_child(board)
			var lbl_y := 0.55
			_text(holder, text, Vector3(0, lbl_y, 0.17), Vector2(0.48, 0.62), fg if fg.a > 0.0 else Color(0.95, 0.95, 0.9), false)
			for c in holder.get_children():
				if c is Label3D:
					(c as Label3D).rotation.x = -deg_to_rad(16.5)
		"wall_sign":
			var ww := w if w > 0.0 else 3.0
			var wh := h if h > 0.0 else 0.8
			var y := 3.6 if lift <= 0.0 else 0.0
			_box(holder, Vector3(ww, wh, 0.15), Vector3(0, y, 0.08), bg if bg.a > 0.0 else Color(0.12, 0.12, 0.14))
			_text(holder, text, Vector3(0, y, 0.165), Vector2(ww * 0.92, wh * 0.78), fg if fg.a > 0.0 else WHITE, false)
		"billboard":
			# With "ad" naming artwork in textures/ads/ (see Ads), the face shows
			# it, sized to its 3.2 : 1 shape; otherwise text on a colour.
			var ad := str(t.get("ad", ""))
			var has_ad := Ads.has(ad)
			var bw := w if w > 0.0 else (9.6 if has_ad else 6.0)
			var bh := h if h > 0.0 else (bw / 3.2 if has_ad else 3.0)
			for x: float in [-bw * 0.3, bw * 0.3]:
				_post(holder, 4.0, 0.18, STEEL, true, Vector3(x, 0, -0.2))
			_box(holder, Vector3(bw + 0.2, bh + 0.2, 0.25), Vector3(0, 4.0 + bh * 0.5, 0), Color(0.3, 0.3, 0.3))
			if has_ad:
				# Boards take turns: a brand's go round its billboards, the
				# tourism board's round the list in their "ads" tag.
				var turns := Ads.rotation(ad, str(t.get("ads", "")))
				var face: MeshInstance3D
				if turns.size() > 1:
					face = Ads.rotating_panel(turns, Vector2(bw, bh), fposmod(p.pos.x * 0.0131 + p.pos.y * 0.0077, 1.0))
				else:
					face = Ads.panel(ad, Vector2(bw, bh))
				face.position = Vector3(0, 4.0 + bh * 0.5, 0.13)
				holder.add_child(face)
			else:
				_box(holder, Vector3(bw, bh, 0.27), Vector3(0, 4.0 + bh * 0.5, 0), bg if bg.a > 0.0 else WHITE)
				_text(holder, text, Vector3(0, 4.0 + bh * 0.5, 0.14), Vector2(bw * 0.9, bh * 0.75), fg if fg.a > 0.0 else BLACK, true, 0.14)
	if not _kit.is_empty():
		# The colours above are sign colours as people pick them (sRGB); the
		# material reads vertex colours as linear, so convert, or every sign
		# comes out paler than its paint (dark green read as sage).
		for k in _kit.colors.size():
			_kit.colors[k] = _kit.colors[k].srgb_to_linear()
		var mi := MeshInstance3D.new()
		mi.mesh = _kit.commit_indexed(null, Materials.get_shared().vertex_colour(0.55))
		mi.visibility_range_end = DRAW_DISTANCE
		holder.add_child(mi)
		if mi.mesh.get_aabb().size.length() < 4.0:
			# A small sign's shadow is a few pixels from 50 m: cast it from the
			# sign's own (plain, few-sided) mesh, shadows-only, that far (W6).
			ShadowProxy.attach(mi, mi.mesh)
	_kit = null
	return holder


## A pole from the ground to `top`, solid.
func _post(holder: Node3D, top: float, radius: float, colour := STEEL, square := false, at := Vector3.ZERO) -> void:
	_kit.color = colour
	if square:
		_kit_box(Vector3(radius * 2.0, top + 0.3, radius * 2.0), at + Vector3(0, (top - 0.3) * 0.5, 0), Basis.IDENTITY)
	else:
		var n := 8
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var p0 := at + Vector3(cos(a0), 0, sin(a0)) * radius
			var p1 := at + Vector3(cos(a1), 0, sin(a1)) * radius
			var out := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
			_kit.quad(p0 + Vector3(0, -0.3, 0), p1 + Vector3(0, -0.3, 0), p1 + Vector3(0, top, 0), p0 + Vector3(0, top, 0), out)
			_kit.tri(at + Vector3(0, top, 0), p0 + Vector3(0, top, 0), p1 + Vector3(0, top, 0), Vector3.UP)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.SOLID
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(radius * 2.0, 0.12), top, maxf(radius * 2.0, 0.12))
	cs.shape = shape
	cs.position = at + Vector3(0, top * 0.5, 0)
	body.add_child(cs)
	holder.add_child(body)


func _box(holder: Node3D, size: Vector3, at: Vector3, colour: Color, solid := false) -> void:
	_kit.color = colour
	_kit_box(size, at, Basis.IDENTITY)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.SOLID
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.position = at
		body.add_child(cs)
		holder.add_child(body)


## A box of `size` centred on `at`, turned by `basis`, into the sign's kit
## in its current colour.
func _kit_box(size: Vector3, at: Vector3, basis: Basis) -> void:
	var h := size * 0.5
	for axis in 3:
		for sgn: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 1.0
			var c := n * h[axis]
			var du := u * h[(axis + 1) % 3]
			var dv := v * h[(axis + 2) % 3]
			_kit.quad(at + basis * (c - du - dv), at + basis * (c + du - dv), at + basis * (c + du + dv), at + basis * (c - du + dv), basis * n)


## A flat polygon (octagon, triangle, circle...) facing +Z, with a grey
## back. With spin 0 a corner points straight down; spin turns it
## anticlockwise as seen from the front.
func _disc(_holder: Node3D, radius: float, sides: int, at: Vector3, colour: Color, spin: float) -> void:
	for k in sides:
		var a0 := spin - PI / 2.0 + TAU * k / sides
		var a1 := spin - PI / 2.0 + TAU * (k + 1) / sides
		var p0 := at + Vector3(cos(a0), sin(a0), 0.0) * radius
		var p1 := at + Vector3(cos(a1), sin(a1), 0.0) * radius
		_kit.color = colour
		_kit.tri(at + Vector3(0, 0, 0.01), p0 + Vector3(0, 0, 0.01), p1 + Vector3(0, 0, 0.01), Vector3.BACK)
		_kit.color = STEEL
		_kit.tri(at - Vector3(0, 0, 0.01), p0 - Vector3(0, 0, 0.01), p1 - Vector3(0, 0, 0.01), Vector3.FORWARD)


## A circle outline: a ring of short bars.
func _ring(holder: Node3D, radius: float, at: Vector3, colour: Color) -> void:
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		_bar(holder, at + Vector3(cos(a), sin(a), 0) * radius, TAU * radius / 16.0 + 0.01, 0.035, a + PI / 2.0, colour)


## A flat bar facing +Z, `length` long, turned `angle` in the sign's plane.
func _bar(_holder: Node3D, at: Vector3, length: float, thick: float, angle: float, colour: Color) -> void:
	_kit.color = colour
	_kit_box(Vector3(length, thick, 0.01), at, Basis(Vector3.BACK, angle))


## The sign-maker's face: one bold sans for every placed sign
## (docs/style.md, lettering is the hero). Preloaded: signs are built on
## the chunk builders' threads.
const SIGN_FONT := preload("res://branding/fonts/LiberationSans-Bold.ttf")


## Text sized to fit `box` (width, height in metres), on the front (and
## the back too when `both`, `back` metres behind the middle).
func _text(holder: Node3D, text: String, at: Vector3, box: Vector2, colour: Color, both: bool, back := 0.0) -> void:
	if text.strip_edges() == "":
		return
	var lines := text.split("\n")
	var font := TEXT_SIZE
	# Measured in the sign face (the table made in prepare), so the
	# lettering fills the board: a guess per character (0.66 em, 1.15 em a
	# line) left long lines a third smaller than they fit (Joe: "the sign's
	# lettering is small").
	var widest := 1.0
	for l in lines:
		widest = maxf(widest, _line_width(l))
	var tall := (_line_height if _line_height > 0.0 else font * 1.15) * lines.size()
	var px := minf(box.x / widest, box.y / tall)
	for side: float in ([1.0, -1.0] if both else [1.0]):
		var label := Label3D.new()
		label.text = text
		label.font = SIGN_FONT
		label.font_size = font
		label.pixel_size = px
		label.outline_size = 0
		label.modulate = colour
		label.double_sided = false
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.visibility_range_end = DRAW_DISTANCE
		label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		if side > 0.0:
			label.position = at
		else:
			label.position = Vector3(at.x, at.y, at.z - 2.0 * back - 0.002)
			label.rotation.y = PI
		holder.add_child(label)
