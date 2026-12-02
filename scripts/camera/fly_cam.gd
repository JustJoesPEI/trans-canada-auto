class_name FlyCam
extends Node3D
## A developer's camera for flying round the town to look it over (F2, in
## developer mode). The player and their car are held where they are while
## it's up; the town is built round the camera as it goes (ChunkStreamer
## follows whichever camera is current), so anywhere you fly fills in.
##
##   Mouse        look
##   W A S D      fly (or the arrows) (along the view; level with the ground in map view)
##   Space, Q     up, down (E and C too)
##   Shift, Alt   four times as fast, a quarter as fast
##   Wheel        cruising speed up and down
##   T            map view: straight down, and back
##   H            the HUD off and on
##   G            put the player (on foot) on the ground under the view
##   F2           back to the player
## A controller's left stick flies, the right stick looks, the triggers go
## up and down.

const SPEED_MIN := 5.0
const SPEED_MAX := 800.0
const LOOK_SENS := 0.0025
const PAD_LOOK := 2.2 ## rad/s at full stick
const MAX_PITCH := deg_to_rad(89.5)

var main: Node3D
var camera: Camera3D
var active := false
## Cruising speed (m/s), kept between flights.
var speed := 40.0
var _yaw := 0.0
var _pitch := deg_to_rad(-45.0)
var _map_view := false
var _saved_pitch := 0.0
var _hud_was := true
var _held_car: Car = null
var _was_current: Camera3D = null


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "FlyCamera"
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)


func toggle() -> void:
	if active:
		stop()
	else:
		start()


func start() -> void:
	var from := get_viewport().get_camera_3d()
	if from == null:
		return
	active = true
	_was_current = from
	# The same lens and look as the game's camera, seeing further.
	camera.fov = from.fov
	camera.near = from.near
	camera.far = maxf(from.far, 4000.0)
	camera.cull_mask = from.cull_mask
	camera.environment = from.environment
	camera.attributes = from.attributes
	var e := from.global_transform.basis.get_euler(EULER_ORDER_YXZ)
	_yaw = e.y
	_pitch = clampf(e.x, -MAX_PITCH, MAX_PITCH)
	# Start up over where you were, looking down at it.
	global_position = from.global_position + Vector3(0, 30.0, 0) + from.global_transform.basis.z * 20.0
	_pitch = minf(_pitch, deg_to_rad(-35.0))
	_map_view = false
	_apply_rotation()
	camera.make_current()
	_hold_player(true)
	set_process(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_say("Fly camera", "WASD, Space/Q up/down, Shift fast, wheel speed, T map view, G drop here, H HUD, F2 back")


func stop() -> void:
	active = false
	set_process(false)
	_hold_player(false)
	if _was_current != null and is_instance_valid(_was_current):
		_was_current.make_current()
	var hud := main.get("hud") as CanvasLayer if main != null else null
	if hud != null:
		hud.visible = true
	var w := main.get("world") as WorldBuilder if main != null else null
	if w != null:
		w.streamer.refresh()


## Holds the player (and the car they're driving) still while the view's away.
func _hold_player(hold: bool) -> void:
	var p := main.get("player") as PlayerController if main != null else null
	if p == null:
		return
	if hold:
		_held_car = p.vehicle if p.vehicle != null and not p.passenger else null
		if _held_car != null:
			_held_car.controls_held = true
		elif p.vehicle == null:
			p.input_enabled = false
	else:
		if _held_car != null and is_instance_valid(_held_car):
			_held_car.controls_held = false
		_held_car = null
		if p.vehicle == null:
			p.input_enabled = true


func _apply_rotation() -> void:
	global_basis = Basis.from_euler(Vector3(_pitch, _yaw, 0.0), EULER_ORDER_YXZ)


func _process(delta: float) -> void:
	# Real time, so it flies the same with the game slowed or paused.
	var dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.1)
	var look := Input.get_vector("camera_left", "camera_right", "camera_up", "camera_down")
	if look.length() > 0.15:
		_yaw -= look.x * PAD_LOOK * dt
		if not _map_view:
			_pitch = clampf(_pitch - look.y * PAD_LOOK * dt, -MAX_PITCH, MAX_PITCH)
		_apply_rotation()
	# The walking keys and stick, as bound (WASD and the arrows by default).
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.15)
	var move := Vector3(stick.x, 0.0, stick.y)
	var up := 0.0
	if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_E): up += 1.0
	if Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_C): up -= 1.0
	up += Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	var s := speed
	if Input.is_physical_key_pressed(KEY_SHIFT): s *= 4.0
	if Input.is_physical_key_pressed(KEY_ALT): s *= 0.25
	# Forward follows the view, except in map view (looking straight down)
	# where W is "up the map" the way the view is turned.
	var fwd := -global_basis.z
	if _map_view:
		fwd = Basis(Vector3.UP, _yaw) * Vector3.FORWARD
	var right := Basis(Vector3.UP, _yaw) * Vector3.RIGHT
	var v := fwd * -move.z + right * move.x
	if v.length() > 1.0:
		v = v.normalized()
	global_position += (v + Vector3.UP * clampf(up, -1.0, 1.0)) * s * dt


func _unhandled_input(event: InputEvent) -> void:
	if not DevMode.on():
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F2:
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		_yaw -= mm.relative.x * LOOK_SENS
		if not _map_view:
			_pitch = clampf(_pitch - mm.relative.y * LOOK_SENS, -MAX_PITCH, MAX_PITCH)
		_apply_rotation()
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = clampf(speed * 1.25, SPEED_MIN, SPEED_MAX)
			_say("Fly speed", "%d km/h" % roundi(speed * 3.6))
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = clampf(speed / 1.25, SPEED_MIN, SPEED_MAX)
			_say("Fly speed", "%d km/h" % roundi(speed * 3.6))
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if k != null:
		# Esc (the pause menu) and the other developer F-keys still work;
		# everything else is the camera's while it's up.
		if k.physical_keycode == KEY_ESCAPE or (k.physical_keycode >= KEY_F1 and k.physical_keycode <= KEY_F12):
			return
		if k.pressed and not k.echo:
			match k.physical_keycode:
				KEY_T:
					_map_view = not _map_view
					if _map_view:
						_saved_pitch = _pitch
						_pitch = -MAX_PITCH
					else:
						_pitch = _saved_pitch
					_apply_rotation()
				KEY_H:
					var hud := main.get("hud") as CanvasLayer
					if hud != null:
						hud.visible = not hud.visible
				KEY_G:
					_drop_player()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_Y:
			_drop_player()
		get_viewport().set_input_as_handled()


## Puts the player on foot on whatever's under the middle of the view (the
## ground, a roof), and flies back to them.
func _drop_player() -> void:
	var p := main.get("player") as PlayerController
	if p == null:
		return
	if p.vehicle != null:
		_say("Fly camera", "get out of the car first to drop here")
		return
	var from := global_position
	var dir := -global_basis.z
	if dir.y > -0.2:
		dir = Vector3.DOWN # looking level: straight down instead
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 3000.0))
	var at: Vector3
	if not hit.is_empty():
		at = hit["position"]
	else:
		var w := main.get("world") as WorldBuilder
		at = Vector3(from.x, w.terrain.height_at(from.x, from.z), from.z)
	var face := Basis(Vector3.UP, _yaw)
	stop()
	main.call(&"send_player_to", Transform3D(face, at + Vector3.UP * 0.6))
	_say("Dropped here", "%d, %d" % [roundi(at.x), roundi(at.z)])


func _say(title: String, sub := "") -> void:
	var hud := main.get("hud") as Hud if main != null else null
	if hud != null:
		hud.show_title(title, sub)
