class_name VehicleWheel
extends Control
## The vehicle wheel: in the driver's seat, holding the Weapon wheel key
## (Tab, or LB on a controller) brings up this wheel in its place, with the
## things a driver does now and then: wipers, the police lights, hitching
## a trailer or a tow strap, strapping the load down, switching seats, and
## the phone and the map (the D-pad works a working vehicle's tool, so
## they're here too). Point with the mouse or the right stick (the left
## one still steers) and let go to do it; let go in the middle to do
## nothing. Time runs at SLOW_TIME while it's up and the view holds still,
## like the weapon wheel (scripts/paint/weapon_wheel.gd).
##
## It looks like the car's own steering wheel (Joe, 2026-12-31, the fifth
## mockup): an '80s two-spoke in moulded vinyl (tan in the old ones, black
## after), the maker's badge on the horn pad, lit from the top left as the
## brochure's sun, and the things to do on strips of label-maker tape
## round it. The wheel turns to point its centre stripe at the one you
## point at; that tape goes red, and what it does is written in pen
## underneath. Shapes in a ShapeBatch, then the letters.
##
## What's on it comes from `entries` (main.gd): an Array of {id, title,
## sub, enabled}, asked for each time it opens. Picking one emits chosen.

signal chosen(id: String)

const SLOW_TIME := 0.4
## px at 1600 x 900: how far the mouse goes (the wheel's reach), the rim's
## middle and its thickness, and where the tapes sit (an ellipse round it).
const OUTER := 210.0
const RIM := 128.0
const RIM_T := 21.0
const TAPE_RX := 232.0
const TAPE_RY := 196.0
const MOUSE_PICK := 24.0
const STICK_PICK := 0.45
## The vinyl: tan in the old cars, black in the rest; the wheel's own light
## comes from the top left.
const TAN := Color("#97764f")
const BLACK_VINYL := Color("#2e2d2c")
const LIGHT := Vector2(-0.6, -0.8)
## Label-maker tape: black, red for the one pointed at.
const TAPE := Color("#1e2024")
const TAPE_RED := Color("#a1281f")
const TAPE_LETTER := Color("#f5f4ee")
## How fast the wheel turns to the one pointed at (per real second).
const TURN_RATE := 14.0

var player: Node3D
## Asked for the slots each time it opens: () -> Array of {id, title, sub, enabled}.
var entries: Callable
var is_open := false
## The slot pointed at, or -1.
var pointed := -1
var slots: Array = []

var _mouse := Vector2.ZERO
var _font: Font
var _pen: Font
var _badge: Font
var _batch: ShapeBatch
## The wheel's turn (radians, clockwise from straight) and its vinyl, badge.
var _turn := 0.0
var _vinyl := TAN
var _brand := ""
var _time_before := 1.0
var _camera_was := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = HudStyle.body_font()
	_pen = HudStyle.pen_font()
	_badge = HudStyle.heading_font()
	_batch = ShapeBatch.new(self)
	visible = false


func setup(who: Node3D, list: Callable) -> void:
	player = who
	entries = list


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var held := InputMap.has_action("weapon_wheel") and Input.is_action_pressed("weapon_wheel") and not GamePause.is_paused(get_tree())
	if held and not is_open and can_open():
		open()
	elif is_open and (not held or not can_open()):
		close(not held)
	if not is_open:
		return
	var stick := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down", 0.0)
	if stick.length() > STICK_PICK:
		pointed = slot_at(stick)
	elif _mouse.length() > MOUSE_PICK:
		pointed = slot_at(_mouse)
	# Turned towards it on real time (the game's is slowed).
	var real := delta / maxf(Engine.time_scale, 0.05)
	_turn = lerp_angle(_turn, _target_turn(), 1.0 - exp(-TURN_RATE * real))
	queue_redraw()


## The wheel's turn that points its stripe at the one pointed at (a real
## wheel turns no more than half round either way).
func _target_turn() -> float:
	if pointed < 0 or slots.is_empty():
		return 0.0
	return wrapf(pointed * TAU / slots.size(), -PI, PI)


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse += (event as InputEventMouseMotion).relative
		if _mouse.length() > OUTER:
			_mouse = _mouse.normalized() * OUTER
		get_viewport().set_input_as_handled() # the view holds still


## In the driver's seat, not out.
func can_open() -> bool:
	if player.has_method("is_out") and bool(player.call("is_out")):
		return false
	for card in get_tree().get_nodes_in_group("counter_menu"):
		if (card as CanvasLayer).visible:
			return false # LB closes the till's card at a drive-thru
	return player.get("vehicle") != null and not bool(player.get("passenger"))


func open() -> void:
	slots = entries.call() if entries.is_valid() else []
	if slots.is_empty():
		return
	is_open = true
	visible = true
	_mouse = Vector2.ZERO
	pointed = -1
	_turn = 0.0
	_dress_for(player.get("vehicle"))
	_time_before = Engine.time_scale
	Engine.time_scale = SLOW_TIME
	var rig: Node = player.get("camera_rig")
	if rig != null:
		_camera_was = rig.is_processing()
		rig.set_process(false)
	queue_redraw()


## The car's own wheel: its maker on the badge, tan vinyl before '93.
func _dress_for(car: Variant) -> void:
	_brand = ""
	_vinyl = BLACK_VINYL
	if car == null or not is_instance_valid(car) or not (car is Car):
		return
	var id := str((car as Car).model_id)
	if not CarModels.MODELS.has(id):
		return
	var m := CarModels.get_model(id)
	_brand = str(m.get("brand", "")).to_upper()
	if int(m.get("year", 2000)) < 1993 and (car as Car).police == null:
		_vinyl = TAN


## Put it away; `take` does the one pointed at (if it can be done now).
func close(take := true) -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	Engine.time_scale = _time_before
	var rig: Node = player.get("camera_rig")
	if rig != null:
		rig.set_process(_camera_was)
	if take and pointed >= 0 and pointed < slots.size() and bool(slots[pointed].get("enabled", true)):
		chosen.emit(str(slots[pointed]["id"]))


## Which slot a direction points at (x right, y down, as on screen).
func slot_at(dir: Vector2) -> int:
	var n := maxi(1, slots.size())
	var a := fposmod(atan2(dir.x, -dir.y), TAU)
	return int(roundf(a / (TAU / n))) % n


func _draw() -> void:
	if not is_open:
		return
	var area := size if size.x > 1.0 and size.y > 1.0 else get_viewport_rect().size
	var k := minf(area.x / 1600.0, area.y / 900.0)
	var mid := area * 0.5
	var n := slots.size()
	var b := _batch
	b.begin()
	_draw_wheel(b, mid, k)
	var tapes: Array = []
	for i in n:
		tapes.append(_tape_shape(b, i, mid, k))
	b.flush()
	_badge_name(mid, k)
	for t in tapes:
		_tape_letters(t)
	draw_set_transform(Vector2.ZERO)
	# What the one pointed at does, in pen under the wheel.
	var note := "Point at one and let go. Let go in the middle for nothing."
	var col := Color(HudStyle.PAPER, 0.85)
	if pointed >= 0 and pointed < n:
		var e: Dictionary = slots[pointed]
		note = str(e.get("sub", ""))
		col = HudStyle.PAPER if bool(e.get("enabled", true)) else Color(HudStyle.PAPER, 0.7)
	if note != "":
		var w := 640.0 * k
		var at := mid + Vector2(-w * 0.5, (TAPE_RY + 62.0) * k)
		var fs := int(25 * k)
		draw_multiline_string_outline(_pen, at, note, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 2, int(6 * k), Color(0.08, 0.08, 0.08, 0.85))
		draw_multiline_string(_pen, at, note, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 2, col)


## Brightness of a surface facing `normal` (screen space) in the wheel's light.
static func _lit(c: Color, normal: Vector2, amount := 0.35) -> Color:
	var f := normal.normalized().dot(LIGHT.normalized())
	return c.lightened(f * amount) if f > 0.0 else c.darkened(-f * amount)


func _draw_wheel(b: ShapeBatch, mid: Vector2, k: float) -> void:
	var r := RIM * k
	var t := RIM_T * k
	var rot := Transform2D(_turn, mid)
	# The shadow it casts on the world, down and right, soft.
	for s in 3:
		var grow := (3 - s) * 3.0 * k
		b.draw_arc(mid + Vector2(7, 12) * k, r, 0.0, TAU, 64, Color(0, 0, 0, 0.09), t + grow * 2.0)
	_shadow_blob(b, rot * (Vector2(0, 12) * k), Vector2(84, 62) * k)
	# The rim: round in section, so each ring across it faces a little in or
	# out, and the light's from the top left whichever way it's turned.
	var segs := 72
	var rings := 6
	for j in rings:
		var u0 := float(j) / rings
		var u1 := float(j + 1) / rings
		var r0 := r - t * 0.5 + t * u0
		var r1 := r - t * 0.5 + t * u1
		var tilt := lerpf(-1.0, 1.0, (u0 + u1) * 0.5) # -1 faces in, 1 out
		var face := sqrt(maxf(0.0, 1.0 - tilt * tilt))
		for i in segs:
			var a0 := TAU * i / segs
			var a1 := TAU * (i + 1) / segs
			var am := (a0 + a1) * 0.5
			var nrm := Vector2.from_angle(am) * tilt
			var c := _lit(_vinyl, nrm, 0.2).darkened((1.0 - face) * 0.3)
			# Moulded finger grips where your hands go, at ten and two and
			# round the bottom: a ridge, then a groove.
			var grip := fposmod(am - _turn, TAU)
			if tilt < -0.2 and (absf(grip - deg_to_rad(210.0)) < 0.35 or absf(grip - deg_to_rad(330.0)) < 0.35) and i % 2 == 0:
				c = c.darkened(0.22)
			b.draw_colored_polygon(PackedVector2Array([
				mid + Vector2.from_angle(a0) * r0, mid + Vector2.from_angle(a1) * r0,
				mid + Vector2.from_angle(a1) * r1, mid + Vector2.from_angle(a0) * r1]), c)
	# The mould's seam round the middle of the rim.
	b.draw_arc(mid, r + t * 0.08, 0.0, TAU, 96, Color(_vinyl.darkened(0.35), 0.55), maxf(1.0, k), true)
	# Two wide spokes dipping to the pad, bevelled: lit along the top edge.
	for side in [-1.0, 1.0]:
		var top_in := Vector2(side * 54.0, -12.0) * k
		var top_out := Vector2(side * (RIM - 6.0), -2.0) * k
		var bot_out := Vector2(side * (RIM - 8.0), 30.0) * k
		var bot_in := Vector2(side * 54.0, 40.0) * k
		var poly := PackedVector2Array([rot * top_in, rot * top_out, rot * bot_out, rot * bot_in])
		b.draw_colored_polygon(poly, _lit(_vinyl, Vector2(0, -0.3).rotated(_turn), 0.3).darkened(0.06))
		b.draw_line(rot * top_in, rot * top_out, _lit(_vinyl, Vector2(0, -1).rotated(_turn), 0.5), 3.0 * k, true)
		b.draw_line(rot * bot_in, rot * bot_out, _lit(_vinyl, Vector2(0, 1).rotated(_turn), 0.5), 3.0 * k, true)
	# The horn pad: raised, a shadow under it, lit on the top, a groove in.
	_round_box(b, rot, Rect2(Vector2(-74, -44) * k + Vector2(5, 9) * k, Vector2(148, 104) * k), 26.0 * k, Color(0, 0, 0, 0.35))
	var steps := 5
	for s in steps:
		var f := float(s) / steps
		var inset := f * 10.0 * k
		var c := _vinyl.darkened(0.12).lerp(_vinyl.lightened(0.14), f)
		_round_box(b, rot, Rect2(Vector2(-72, -46) * k + Vector2.ONE * inset + Vector2(0, -f * 2.0) * k, Vector2(144, 102) * k - Vector2.ONE * inset * 2.0), maxf(4.0, 24.0 * k - inset), c)
	_round_box(b, rot, Rect2(Vector2(-58, -32) * k, Vector2(116, 74) * k), 16.0 * k, _vinyl.darkened(0.2), false, 2.0 * k)
	# The badge: a chrome oval.
	var badge := Rect2(Vector2(-42, -4) * k, Vector2(84, 30) * k)
	_round_box(b, rot, badge.grow(2.0 * k), 15.0 * k, Color("#4a4c4f"))
	_round_box(b, rot, badge, 13.0 * k, Color("#b9bcc1"))
	_round_box(b, rot, Rect2(badge.position + Vector2(4, 2) * k, Vector2(badge.size.x - 8.0 * k, badge.size.y * 0.42)), 10.0 * k, Color("#d9dce0"))
	# The straight-ahead stripe on the rim's top, cloth tape.
	for d in range(-3, 4):
		var a := -PI * 0.5 + _turn + d * 0.016
		b.draw_line(mid + Vector2.from_angle(a) * (r - t * 0.55), mid + Vector2.from_angle(a) * (r + t * 0.55), Color("#efe9d8"), 2.0 * k, true)



## The maker's name on the badge, turned with the wheel (after the shapes).
func _badge_name(mid: Vector2, k: float) -> void:
	if _brand != "":
		var fs := int(24 * k)
		var w := _badge.get_string_size(_brand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_set_transform(mid, _turn)
		draw_string(_badge, Vector2(-w * 0.5, 20.0 * k), _brand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#2a2c30"))
		draw_set_transform(Vector2.ZERO)


func _shadow_blob(b: ShapeBatch, at: Vector2, half: Vector2) -> void:
	for s in 4:
		var g := 1.0 + s * 0.12
		var pts := PackedVector2Array()
		for i in 24:
			var a := TAU * i / 24.0
			pts.append(at + Vector2(cos(a) * half.x * g, sin(a) * half.y * g))
		b.draw_colored_polygon(pts, Color(0, 0, 0, 0.05))


## A rounded box in the wheel's frame (turned with it).
func _round_box(b: ShapeBatch, xf: Transform2D, rect: Rect2, radius: float, c: Color, filled := true, width := 1.0) -> void:
	var pts := PackedVector2Array()
	var rr := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var corners := [rect.position + Vector2(rect.size.x - rr, rr), rect.end - Vector2(rr, rr), Vector2(rect.position.x + rr, rect.end.y - rr), rect.position + Vector2(rr, rr)]
	for ci in 4:
		for s in 5:
			var a := -PI * 0.5 + ci * PI * 0.5 + s * PI * 0.125
			pts.append(xf * (corners[ci] + Vector2.from_angle(a) * rr))
	if filled:
		b.draw_colored_polygon(pts, c)
	else:
		pts.append(pts[0])
		b.draw_polyline(pts, c, width, true)


## A slot's strip of label-maker tape (the shapes); what its letters need.
func _tape_shape(b: ShapeBatch, i: int, mid: Vector2, k: float) -> Dictionary:
	var e: Dictionary = slots[i]
	var on := bool(e.get("enabled", true))
	var lit := i == pointed
	var title := str(e["title"]).to_upper()
	var fs := int((21.0 if lit else 18.0) * k)
	var gap := 2.0 * k
	var w := 0.0
	for ch in title:
		w += _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + gap
	w += 22.0 * k
	var h := fs + 14.0 * k
	var a := -PI * 0.5 + i * TAU / slots.size()
	var dir := Vector2.from_angle(a)
	# Sat round the wheel with its near end towards it.
	var at := mid + Vector2(dir.x * TAPE_RX, dir.y * TAPE_RY) * k + Vector2(dir.x * w * 0.5 * absf(dir.x) * 0.6, 0.0)
	var tilt := deg_to_rad(float((i * 7) % 5 - 2) * 0.9)
	var xf := Transform2D(tilt, at)
	var rect := Rect2(Vector2(-w * 0.5, -h * 0.5), Vector2(w, h))
	var colour := TAPE_RED if lit else TAPE
	_round_box(b, Transform2D(tilt, at + Vector2(2, 5) * k), rect, 5.0 * k, Color(0, 0, 0, 0.35))
	_round_box(b, xf, rect, 5.0 * k, colour)
	# The tape's sheen along the top, and the embossed groove under it.
	b.draw_line(xf * Vector2(-w * 0.5 + 6 * k, -h * 0.5 + 3 * k), xf * Vector2(w * 0.5 - 6 * k, -h * 0.5 + 3 * k), colour.lightened(0.25), maxf(1.0, k), true)
	b.draw_line(xf * Vector2(-w * 0.5 + 6 * k, h * 0.5 - 3 * k), xf * Vector2(w * 0.5 - 6 * k, h * 0.5 - 3 * k), colour.darkened(0.35), maxf(1.0, k), true)
	var letter := TAPE_LETTER if on else TAPE_LETTER.lerp(colour, 0.55)
	return {"xf": xf, "text": title, "fs": fs, "x": -w * 0.5 + 11.0 * k, "y": fs * 0.36, "gap": gap, "colour": letter, "seed": i, "k": k}


## The tape's raised capitals, each pressed a little off the line.
func _tape_letters(t: Dictionary) -> void:
	draw_set_transform_matrix(t["xf"])
	var x: float = t["x"]
	var fs: int = t["fs"]
	var k: float = t["k"]
	var i := 0
	for ch in str(t["text"]):
		var dy := sin(float(int(t["seed"]) * 13 + i * 7)) * 1.1 * k
		# The emboss: a dark edge under each letter.
		draw_char(_font, Vector2(x, float(t["y"]) + dy + k), ch, fs, Color(0, 0, 0, 0.45))
		draw_char(_font, Vector2(x, float(t["y"]) + dy), ch, fs, t["colour"])
		x += _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(t["gap"])
		i += 1
