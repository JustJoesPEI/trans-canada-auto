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
## Quiet, because it's looked at a lot (Joe, 2027-01-01: the paint can lid
## "doesn't make sense", a scratch ticket "too much, it should be subtle"):
## nothing behind it, the street shows through. The guns are on strips of
## label-maker tape round the middle (DrawnKit, as on the steering wheel):
## the one pointed at red and a little bigger, ones you don't own faded. A
## loonie slides from the middle towards the one you point at, and its
## name, paint left and what it's for are one line in pen underneath.
## Shapes in a ShapeBatch, then the letters.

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
## px at 1600 x 900: where the tapes sit (an ellipse round the middle),
## how far out the loonie slides, and its size.
const TAPE_RX := 171.0
const TAPE_RY := 125.0
const COIN_OUT := Vector2(58.0, 43.0)
const COIN_R := 18.0
## The loonie: its gold, the rim a shade darker, the loon in relief.
const COIN := Color("#deb84a")
const COIN_RIM := Color("#c49c34")
const COIN_LOON := Color("#b08a28")
## How fast it slides to the one pointed at (per real second).
const SLIDE_RATE := 16.0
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
var _batch: ShapeBatch
## Where the loonie is, from the middle (0..1 of COIN_OUT on each axis).
var _coin := Vector2.ZERO
var _time_before := 1.0
var _camera_was := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = HudStyle.body_font()
	_pen = HudStyle.pen_font()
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
	_coin = _coin.lerp(coin_target(), 1.0 - exp(-SLIDE_RATE * real))
	queue_redraw()


## Where the loonie goes: out towards the one pointed at, or the middle.
func coin_target() -> Vector2:
	if pointed < 0:
		return Vector2.ZERO
	return Vector2.from_angle(-PI * 0.5 + pointed * TAU / _ids.size())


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
	_coin = coin_target()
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
	var b := _batch
	b.begin()
	var tapes: Array = []
	for i in _ids.size():
		tapes.append(_tape(b, i, mid, k))
	b.draw_circle(mid, 3.0 * k, Color(HudStyle.INK, 0.6))
	b.draw_circle(mid, 2.0 * k, HudStyle.PAPER)
	_loonie(b, mid + _coin * COIN_OUT * k, k)
	b.flush()
	for t in tapes:
		DrawnKit.tape_letters(self, _font, t)
	# The one pointed at, in pen underneath: its name, paint left, what for.
	if pointed >= 0:
		var id := str(_ids[pointed])
		var w := PaintWeapons.get_weapon(id)
		var marker: PaintMarker = player.get("marker")
		var note := '"%s". ' % str(w["name"])
		if _owns(id) and marker != null:
			note += "%d of %d. " % [marker.ammo_for(id), int(w["hopper"])]
		note += str(BLURBS.get(id, "")) + ("" if _owns(id) else " Sold at Ervin's.")
		var nw := 620.0 * k
		var at := mid + Vector2(-nw * 0.5, (TAPE_RY + 52.0) * k)
		var nfs := int(22 * k)
		draw_multiline_string_outline(_pen, at, note, HORIZONTAL_ALIGNMENT_CENTER, nw, nfs, 2, int(5 * k), Color(0.08, 0.08, 0.08, 0.85))
		draw_multiline_string(_pen, at, note, HORIZONTAL_ALIGNMENT_CENTER, nw, nfs, 2, HudStyle.PAPER if _owns(id) else Color(HudStyle.PAPER, 0.75))


## The loonie: eleven sides, a darker rim, a loon on the water, the light
## catching its top left edge, and its shadow.
func _loonie(b: ShapeBatch, at: Vector2, k: float) -> void:
	var r := COIN_R * k
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var shadow := PackedVector2Array()
	for i in 11:
		var d := Vector2.from_angle(TAU * i / 11.0 - PI * 0.5)
		outer.append(at + d * r)
		inner.append(at + d * r * 0.82)
		shadow.append(at + Vector2(3, 5) * k + d * r)
	b.draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	b.draw_colored_polygon(outer, COIN_RIM)
	b.draw_colored_polygon(inner, COIN)
	b.draw_arc(at, r * 0.86, deg_to_rad(200.0), deg_to_rad(280.0), 8, Color("#faeaa8"), 1.6 * k, true)
	# The loon: a body on the water and its head.
	var body := PackedVector2Array()
	for i in 12:
		var a := TAU * i / 12.0
		body.append(at + Vector2(-1.5 + cos(a) * 7.5, 2.0 + sin(a) * 3.0) * k)
	b.draw_colored_polygon(body, COIN_LOON)
	b.draw_circle(at + Vector2(5.0, -3.0) * k, 3.0 * k, COIN_LOON)
	b.draw_line(at + Vector2(-11, 7) * k, at + Vector2(11, 7) * k, COIN_LOON, 1.2 * k, true)


## A gun's strip of label-maker tape round the middle.
func _tape(b: ShapeBatch, i: int, mid: Vector2, k: float) -> Dictionary:
	var id := str(_ids[i])
	var owned := _owns(id)
	var lit := i == pointed
	var title := str(PaintWeapons.get_weapon(id)["type"]).to_upper()
	var fs := int((16.0 if lit else 14.0) * k)
	var w := DrawnKit.tape_width(_font, title, fs, k)
	var dir := Vector2.from_angle(-PI * 0.5 + i * TAU / _ids.size())
	var at := mid + Vector2(dir.x * TAPE_RX, dir.y * TAPE_RY) * k + Vector2(dir.x * w * 0.5 * absf(dir.x) * 0.6, 0.0)
	var tilt := deg_to_rad(float((i * 7) % 5 - 2) * 0.9)
	var colour := DrawnKit.TAPE_RED if lit else DrawnKit.TAPE
	var letter := DrawnKit.TAPE_LETTER if owned else DrawnKit.TAPE_LETTER.lerp(colour, 0.6)
	return DrawnKit.tape(b, _font, title, fs, at, tilt, colour, letter, k, i)
