class_name WeaponWheel
extends Control
## The weapon wheel (docs/design.md section 2, "Markers and throwables you
## can buy": "a weapon wheel (hold a key) swaps between them"). Hold the
## Weapon wheel key (Tab, or LB on a controller) and a wheel of the five
## comes up in the middle of the screen; point at one with the mouse or
## either stick and let go to take it out. Ones you don't own yet are
## there, greyed and locked, so you know what's to come. While it's open
## time runs at SLOW_TIME (single player), the view holds still and the
## marker doesn't fire.
##
## It works on whoever `setup` gives it (the player): on foot, or leaning
## out of a passenger seat; not while driving (the same key brings up the
## vehicle wheel there: scripts/ui/vehicle_wheel.gd). What's owned is
## GameState.owned_weapons; the switch is PaintMarker.switch_to, which
## keeps each weapon's ammo.
##
## It looks like the lid of a can of paint from Ervin's, seen from above
## (Joe, 2027-01-01: "the same idea" as the steering wheel): a rolled tin
## edge, pressed rings, the store stamped round it, your paint dried in the
## groove, and a wooden stir stick laid across it that swings to the one
## you point at, its tip dipped in your colour. The guns are on strips of
## label-maker tape round it (DrawnKit); the one pointed at goes red, the
## one you're holding has a dab of your paint, ones you don't own are
## faded, and the pointed one's name, paint left and what it's for are in
## pen underneath. Shapes in a ShapeBatch, then the letters.

## A weapon was taken out.
signal chosen(id: String)

## Time while it's open (1 is normal). Not in the design: "slows a little".
const SLOW_TIME := 0.3
## px at 1600 x 900: the wheel's outer and inner radius.
const OUTER := 210.0
const INNER := 92.0
## px of mouse movement (or stick tilt, 0..1) before a slot is picked.
const MOUSE_PICK := 24.0
const STICK_PICK := 0.45
## px at 1600 x 900: the lid, its rolled edge, where the tapes sit.
const LID := 118.0
const EDGE_T := 16.0
const TAPE_RX := 226.0
const TAPE_RY := 190.0
## Tin, and the stir stick's wood.
const TIN := Color("#a7abb0")
const WOOD := Color("#d9b27c")
const STICK_PRINT := Color("#8a3a2e")
## How fast the stick swings to the one pointed at (per real second).
const TURN_RATE := 14.0
## What each one is for, under its name in the middle (design's "How it plays").
const BLURBS := {
	"islander": "Semi-auto. The one everybody starts with.",
	"farmhand": "Scoped pump action. Slow, dead accurate, hits count 2.",
	"lobbyist": "Full auto. Sprays 15 a second, empties fast.",
	"jam_jars": "Hold Fire to wind up, let go to throw. Bursts after 1.5 s.",
	"tourist_season": "Lobs paint bombs. Big splash, slow to reload.",
}

var player: Node3D
## True while it's up.
var is_open := false
## The slot pointed at (index into PaintWeapons.ALL), or -1.
var pointed := -1

var _ids: Array = PaintWeapons.ALL.keys()
var _mouse := Vector2.ZERO
var _font: Font
var _pen: Font
var _head: Font
var _batch: ShapeBatch
## The stir stick's angle (radians clockwise from twelve).
var _turn := 0.0
var _time_before := 1.0
var _camera_was := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = HudStyle.body_font()
	_pen = HudStyle.pen_font()
	_head = HudStyle.heading_font()
	_batch = ShapeBatch.new(self)
	visible = false


## Who it changes the weapon of: a PlayerController (marker, vehicle,
## camera_rig, and PassengerSeat when a passenger).
func setup(who: Node3D) -> void:
	player = who


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var held := InputMap.has_action("weapon_wheel") and Input.is_action_pressed("weapon_wheel") and not GamePause.is_paused(get_tree())
	if held and not is_open and can_open():
		open()
	elif is_open and (not held or not can_open()):
		close(held == false)
	if not is_open:
		return
	var stick := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down", 0.0)
	var left := Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.0)
	if left.length() > stick.length():
		stick = left
	if stick.length() > STICK_PICK:
		pointed = slot_at(stick)
	elif _mouse.length() > MOUSE_PICK:
		pointed = slot_at(_mouse)
	var real := delta / maxf(Engine.time_scale, 0.05)
	_turn = lerp_angle(_turn, target_turn(), 1.0 - exp(-TURN_RATE * real))
	queue_redraw()


## The stick's angle pointing at the one pointed at.
func target_turn() -> float:
	return _turn if pointed < 0 else pointed * TAU / _ids.size()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		_mouse += (event as InputEventMouseMotion).relative
		if _mouse.length() > OUTER:
			_mouse = _mouse.normalized() * OUTER
		get_viewport().set_input_as_handled() # the view holds still


## On foot, or a passenger; not driving, not out.
func can_open() -> bool:
	if player.has_method("is_out") and bool(player.call("is_out")):
		return false
	var car: Variant = player.get("vehicle")
	if car != null:
		return bool(player.get("passenger"))
	return true


func open() -> void:
	is_open = true
	visible = true
	_mouse = Vector2.ZERO
	pointed = _ids.find(_current_id())
	_turn = target_turn()
	_time_before = Engine.time_scale
	Engine.time_scale = SLOW_TIME
	player.set("fire_blocked", true)
	var rig: Node = player.get("camera_rig")
	if rig != null:
		_camera_was = rig.is_processing()
		rig.set_process(false)
	queue_redraw()


## Put it away; `take` takes out the one pointed at (if it's owned).
func close(take := true) -> void:
	is_open = false
	visible = false
	Engine.time_scale = _time_before
	player.set("fire_blocked", false)
	var rig: Node = player.get("camera_rig")
	if rig != null:
		rig.set_process(_camera_was)
	if take and pointed >= 0:
		select(str(_ids[pointed]))


## Take out a weapon by id, if it's owned. Returns whether it changed.
func select(id: String) -> bool:
	if not _owns(id) or id == _current_id():
		return false
	var marker: PaintMarker = player.get("marker")
	marker.switch_to(PaintWeapons.get_weapon(id))
	chosen.emit(id)
	return true


## Which slot a direction points at (x right, y down, as on screen).
func slot_at(dir: Vector2) -> int:
	var n := _ids.size()
	# Slot 0 at the top, going round clockwise.
	var a := fposmod(atan2(dir.x, -dir.y), TAU)
	return int(roundf(a / (TAU / n))) % n


func _current_id() -> String:
	var marker: PaintMarker = player.get("marker")
	return str(marker.weapon.get("id", "islander")) if marker != null else "islander"


func _owns(id: String) -> bool:
	var gs := get_tree().root.get_node_or_null("GameState")
	return id == "islander" or (gs != null and bool(gs.call("owns_weapon", id)))


func _draw() -> void:
	if not is_open:
		return
	var area := size if size.x > 1.0 and size.y > 1.0 else get_viewport_rect().size
	var k := minf(area.x / 1600.0, area.y / 900.0)
	var mid := area * 0.5
	var paint: Color = player.get("paint_colour") if player.get("paint_colour") != null else Color(0.0, 0.8, 0.72)
	var b := _batch
	b.begin()
	_draw_lid(b, mid, k, paint)
	var stick := _draw_stick(b, mid, k, paint)
	var tapes: Array = []
	for i in _ids.size():
		tapes.append(_tape(b, i, mid, k, paint))
	b.flush()
	# What's stamped round the lid, pressed in: a light edge under dark.
	var stamp := "ERVIN'S  ·  PAINTBALL FILL  ·  CHARLATOWN  ·  3.78 L"
	var fs := int(12 * k)
	var sr := (LID - EDGE_T - 12.0) * k
	DrawnKit.arc_text(self, _font, stamp, fs, mid + Vector2(0.7, 0.7) * k, sr, -PI * 0.5, Color(1, 1, 1, 0.45))
	DrawnKit.arc_text(self, _font, stamp, fs, mid, sr, -PI * 0.5, Color(0.25, 0.27, 0.3, 0.75))
	# The store's name printed on the stick's dry end.
	var sfs := int(15 * k)
	var sw := _head.get_string_size("ERVIN'S", HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
	draw_set_transform(stick, _turn - PI * 0.5)
	draw_string(_head, Vector2(-sw * 0.5, sfs * 0.35), "ERVIN'S", HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, STICK_PRINT)
	draw_set_transform(Vector2.ZERO)
	for t in tapes:
		DrawnKit.tape_letters(self, _font, t)
	# The pointed one in pen underneath: its name, paint left, what it's for.
	if pointed >= 0:
		var id := str(_ids[pointed])
		var w := PaintWeapons.get_weapon(id)
		var marker: PaintMarker = player.get("marker")
		var note := '"%s". ' % str(w["name"])
		if _owns(id) and marker != null:
			note += "%d of %d. " % [marker.ammo_for(id), int(w["hopper"])]
		note += str(BLURBS.get(id, "")) + ("" if _owns(id) else " Sold at Ervin's.")
		var nw := 660.0 * k
		var at := mid + Vector2(-nw * 0.5, (TAPE_RY + 62.0) * k)
		var nfs := int(25 * k)
		draw_multiline_string_outline(_pen, at, note, HORIZONTAL_ALIGNMENT_CENTER, nw, nfs, 2, int(6 * k), Color(0.08, 0.08, 0.08, 0.85))
		draw_multiline_string(_pen, at, note, HORIZONTAL_ALIGNMENT_CENTER, nw, nfs, 2, HudStyle.PAPER if _owns(id) else Color(HudStyle.PAPER, 0.75))


## The lid from above: its shadow, the rolled edge, the well it sits in,
## the face with two pressed rings, your paint dried in the groove.
func _draw_lid(b: ShapeBatch, mid: Vector2, k: float, paint: Color) -> void:
	var r := LID * k
	var t := EDGE_T * k
	for s in 4:
		b.draw_circle(mid + Vector2(8, 13) * k, r + t * 0.5 + (4 - s) * 3.0 * k, Color(0, 0, 0, 0.08))
	DrawnKit.tube_ring(b, mid, r, t, TIN, 0.4)
	# The well inside the edge, in shadow at the top left where the edge
	# stands over it.
	var well := r - t * 0.5 - 6.0 * k
	b.draw_circle(mid, well + 6.0 * k, TIN.darkened(0.35))
	b.draw_circle(mid + Vector2(2.0, 2.5) * k, well, TIN.darkened(0.1))
	# The face, a little lighter to the top left.
	var face := well - 3.0 * k
	b.draw_circle(mid, face, TIN.lightened(0.06))
	for s in 4:
		b.draw_circle(mid + Vector2(-0.18, -0.24) * face * (s + 1) * 0.16, face * (0.9 - s * 0.18), Color(1, 1, 1, 0.035))
	# Two pressed rings: dark on the lit side of the groove, light on the other.
	for rf in [0.66, 0.38]:
		var rr: float = face * rf
		for i in 48:
			var a0 := TAU * i / 48.0
			var a1 := TAU * (i + 1) / 48.0
			var nrm := Vector2.from_angle((a0 + a1) * 0.5)
			var c := DrawnKit.lit(TIN, -nrm, 0.35)
			b.draw_line(mid + Vector2.from_angle(a0) * rr, mid + Vector2.from_angle(a1) * rr, c, 3.0 * k)
		b.draw_arc(mid, rr + 2.0 * k, 0.0, TAU, 48, Color(1, 1, 1, 0.18), 1.0 * k, true)
	# Your paint, dried in the well round the bottom left, a run over the
	# edge and a couple of spots on the face.
	var dried := paint.darkened(0.12)
	var a_from := deg_to_rad(60.0)
	var a_to := deg_to_rad(135.0)
	var pts := PackedVector2Array()
	for i in 17:
		var a := lerpf(a_from, a_to, i / 16.0)
		pts.append(mid + Vector2.from_angle(a) * (well + 5.0 * k + sin(i * 1.7) * 1.5 * k))
	for i in 17:
		var a := lerpf(a_to, a_from, i / 16.0)
		var thick := (3.0 + 4.0 * sin(PI * (1.0 - i / 16.0))) * k
		pts.append(mid + Vector2.from_angle(a) * (well - thick))
	b.draw_colored_polygon(pts, dried)
	var run := mid + Vector2.from_angle(deg_to_rad(105.0)) * (r + t * 0.1)
	var out := Vector2.from_angle(deg_to_rad(105.0))
	b.draw_line(run - out * 14.0 * k, run + out * 10.0 * k, dried, 7.0 * k, true)
	b.draw_circle(run + out * 11.0 * k, 5.0 * k, dried)
	b.draw_circle(run + out * 11.0 * k + Vector2(-1.5, -1.5) * k, 1.6 * k, Color(1, 1, 1, 0.35))
	b.draw_circle(mid + Vector2(-30, 52) * k, 3.0 * k, dried)
	b.draw_circle(mid + Vector2(-44, 40) * k, 1.8 * k, dried)


## The stir stick across the lid, from behind the middle out past the
## edge towards the one pointed at; the outer end dipped in your paint.
## Returns where the store's name goes on it.
func _draw_stick(b: ShapeBatch, mid: Vector2, k: float, paint: Color) -> Vector2:
	var dir := Vector2.from_angle(_turn - PI * 0.5)
	var xf := Transform2D(_turn, mid) # x across the stick, -y out along it
	var w := 26.0 * k
	var from := 46.0 * k
	var to := (LID + 44.0) * k
	var body := Rect2(Vector2(-w * 0.5, -to), Vector2(w, to + from))
	DrawnKit.round_box(b, Transform2D(_turn, mid + Vector2(6, 10) * k), body, w * 0.5, Color(0, 0, 0, 0.3))
	DrawnKit.round_box(b, xf, body, w * 0.5, WOOD)
	# The light along its top-left edge, whichever way it lies.
	var side := Vector2(1, 0).rotated(_turn)
	var lit_side := -1.0 if side.dot(DrawnKit.LIGHT) > 0.0 else 1.0
	b.draw_line(xf * Vector2(lit_side * -w * 0.42, -to + w * 0.5), xf * Vector2(lit_side * -w * 0.42, from - w * 0.5), WOOD.lightened(0.25), 2.0 * k, true)
	b.draw_line(xf * Vector2(lit_side * w * 0.42, -to + w * 0.5), xf * Vector2(lit_side * w * 0.42, from - w * 0.5), WOOD.darkened(0.2), 2.0 * k, true)
	# The grain.
	for g in [-0.22, 0.05, 0.28]:
		var pts := PackedVector2Array()
		for s in 9:
			var y := lerpf(from - 8.0 * k, -to * 0.45, s / 8.0)
			pts.append(xf * Vector2(w * (g + sin(s * 1.3 + g * 9.0) * 0.04), y))
		b.draw_polyline(pts, WOOD.darkened(0.14), 1.0 * k, true)
	# Dipped: the last third in your paint, a wavy line where it stops.
	var dip := -to * 0.58
	var pts2 := PackedVector2Array()
	for s in 9:
		var x := lerpf(-w * 0.5, w * 0.5, s / 8.0)
		pts2.append(xf * Vector2(x, dip + sin(s * 1.9) * 3.0 * k))
	pts2.append(xf * Vector2(w * 0.5, -to + w * 0.5))
	pts2.append(xf * Vector2(-w * 0.5, -to + w * 0.5))
	b.draw_colored_polygon(pts2, paint)
	b.draw_circle(xf * Vector2(0, -to + w * 0.5), w * 0.5, paint)
	b.draw_line(xf * Vector2(lit_side * -w * 0.3, dip - 6.0 * k), xf * Vector2(lit_side * -w * 0.3, -to + w * 0.6), Color(1, 1, 1, 0.3), 2.5 * k, true)
	return mid + dir * (to * 0.32)


## A gun's strip of label-maker tape round the lid.
func _tape(b: ShapeBatch, i: int, mid: Vector2, k: float, paint: Color) -> Dictionary:
	var id := str(_ids[i])
	var owned := _owns(id)
	var lit := i == pointed
	var title := str(PaintWeapons.get_weapon(id)["type"]).to_upper()
	var fs := int((21.0 if lit else 18.0) * k)
	var w := DrawnKit.tape_width(_font, title, fs, k)
	var dir := Vector2.from_angle(-PI * 0.5 + i * TAU / _ids.size())
	var at := mid + Vector2(dir.x * TAPE_RX, dir.y * TAPE_RY) * k + Vector2(dir.x * w * 0.5 * absf(dir.x) * 0.6, 0.0)
	var tilt := deg_to_rad(float((i * 7) % 5 - 2) * 0.9)
	var colour := DrawnKit.TAPE_RED if lit else DrawnKit.TAPE
	var letter := DrawnKit.TAPE_LETTER if owned else DrawnKit.TAPE_LETTER.lerp(colour, 0.6)
	var t := DrawnKit.tape(b, _font, title, fs, at, tilt, colour, letter, k, i)
	# The one in your hands: a dab of your paint on the end of its tape.
	if id == _current_id():
		var xf: Transform2D = t["xf"]
		var end := xf * Vector2(float(t["w"]) * 0.5, -float(t["h"]) * 0.5)
		b.draw_circle(end + Vector2(1, 2) * k, 7.0 * k, Color(0, 0, 0, 0.3))
		b.draw_circle(end, 7.0 * k, paint)
		b.draw_circle(end + Vector2(-2, -2) * k, 2.2 * k, Color(1, 1, 1, 0.4))
	return t
