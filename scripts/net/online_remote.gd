class_name OnlineRemote
extends Node3D
## Another player, as this game draws them (OnlineWorld makes one for each):
## their body walking where they walk, or their car driving where they
## drive, from the states their game sends (OnlineState) about a tenth of a
## second behind, so there's always a state on each side to move between.
## Their name over their head (or their car's roof).
##
## Their car is a real Car of the same model, paint and parts, held on rails
## (Car.net_puppet): placed each step, its wheels, steering, lamps, engine
## and horn as they say. It's solid: your car hits it like it hits traffic,
## and traffic sees it and gives way. Nobody else can get into it.

## How far behind their latest state they're shown (s): two sends and a
## bit, so a late or lost packet doesn't stop them.
const DELAY := 0.12
## How far past the latest state they're carried on along their speed,
## when nothing new comes (s), before they're held where they are: a car
## keeps going the way it was (a second's worth), a person stops sooner.
const EXTRAPOLATE := 0.35
const EXTRAPOLATE_CAR := 1.0
## When news comes late (a lost second on a bad connection) and where they
## really are isn't where they'd been carried on to, the difference is
## eased out over about this long (s) instead of jumping.
const EASE := 0.2
## Differences smaller than this (m) a step are just their driving.
const EASE_FROM := 0.15
## Further off than this from where they should be, they're put there
## rather than slid (m): a respawn, the jail, a long drop out.
const SNAP := 25.0
## The name tag: over the head, drawn out to this far (m).
const TAG_DISTANCE := 160.0

var id := 0
var info: Dictionary = {}
var model: HumanoidModel
var car: Car = null
var tag: Label3D

## States waiting to be shown: [their clock (s), state Dictionary], oldest first.
var _buffer: Array = []
var _last_t := -1.0
## Their clock to this one's (s): eased toward the smallest gap seen lately
## (the fastest packet's), never jumped, so what's shown never skips.
var _offset := INF
var _target := INF
var _window_min := INF
var _window_t := 0.0
var _shown: Dictionary = {}
## What's drawn is where they are plus this, eased to nothing (EASE).
var _err := Vector3.ZERO
var _drawn := Vector3.INF
var _drawn_vel := Vector3.ZERO
var _drawn_at := -1.0
var _foot_yaw := NAN
var _last_speed := 0.0
var _vehicle_key := ""


func setup(peer_id: int, peer_info: Dictionary) -> void:
	id = peer_id
	info = peer_info
	name = "Online_%d" % id


func _ready() -> void:
	process_physics_priority = -10 # before the cars: its car is placed before it steps
	model = HumanoidModel.new()
	model.name = "Model"
	add_child(model)
	var look: Variant = info.get("look", {})
	model.set_look(look if look is Dictionary and not (look as Dictionary).is_empty() else PlayerLook.default_look())
	tag = Label3D.new()
	tag.name = "Tag"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.fixed_size = true
	tag.pixel_size = 0.0011
	tag.font = HudStyle.heading_font()
	tag.font_size = 30
	tag.outline_size = 10
	tag.modulate = HudStyle.PAPER
	tag.outline_modulate = HudStyle.OUTLINE
	tag.no_depth_test = false
	tag.visibility_range_end = TAG_DISTANCE
	tag.text = str(info.get("name", "Islander"))
	add_child(tag)
	visible = false # till their first state comes
	refresh_vehicle()


func _exit_tree() -> void:
	if car != null and is_instance_valid(car):
		car.queue_free()
	car = null


## Their wanted level, shown on their tag: the police are after them.
func refresh_info(peer_info: Dictionary) -> void:
	info = peer_info
	var w := int(info.get("wanted", 0))
	tag.text = str(info.get("name", "Islander")) + ("  " + "★".repeat(w) if w > 0 else "")


## They got into a car, or out: their car made (or let go), their body put
## in its seat or back on its feet.
func refresh_vehicle() -> void:
	var desc: Dictionary = info.get("vehicle", {})
	var key := "" if desc.is_empty() else "%s|%s|%s|%s|%s" % [desc.get("model", ""), desc.get("paint", ""), desc.get("livery", ""), desc.get("unit", 0), desc.get("parts", [])]
	if key == _vehicle_key:
		return
	_vehicle_key = key
	if car != null:
		_unseat()
		car.queue_free()
		car = null
	if desc.is_empty():
		return
	car = Car.new()
	var m := str(desc.get("model", "civique"))
	car.model_id = m if CarModels.has_model(m) else "civique"
	var paint: Variant = desc.get("paint", Color.WHITE)
	car.paint = paint if paint is Color else Color.WHITE
	car.livery = str(desc.get("livery", ""))
	car.unit = int(desc.get("unit", 0))
	var parts: Array[String] = []
	for p: Variant in desc.get("parts", []):
		parts.append(str(p))
	car.parts = parts
	car.name = "OnlineCar_%d" % id
	car.owner_id = "online:%d" % id # locked to everyone else (Car.owner_id)
	car.net_puppet = true
	var s: Dictionary = _shown if not _shown.is_empty() else {}
	get_parent().add_child(car)
	if s.has("pos"):
		car.global_transform = Transform3D(Basis(s.rot), s.pos)
	car.reset_physics_interpolation()
	car.set_rail(true)
	car.driver = self
	if str(desc.get("seat", "drive")) == "drive":
		_seat_in(car)
	else:
		model.visible = false # (a passenger: kept out of sight for now)


func _seat_in(c: Car) -> void:
	if c.seat == null:
		model.visible = false
		return
	model.reparent(c.seat, false)
	model.transform = Transform3D.IDENTITY
	model.position = Vector3(0.0, -model.height / 1.75 * 0.93, 0.0)
	model.seated = true
	var to_model := model.global_transform.affine_inverse() * c.global_transform
	var grips: Array = []
	for p: Vector3 in c.steering_grips():
		grips.append(to_model * p)
	model.seated_grips = grips
	model.set_wheel_hands(not grips.is_empty())
	var feet: Array = []
	for p: Vector3 in c.pedal_points():
		feet.append(to_model * p)
	model.seated_feet = feet
	model.visible = true
	tag.reparent(c, false)
	tag.position = Vector3(0.0, float(c.shape.get("height", 1.5)) + 0.7, 0.0)


func _unseat() -> void:
	if model.get_parent() != self:
		model.reparent(self, false)
	model.transform = Transform3D.IDENTITY
	model.seated = false
	model.seated_grips = []
	model.seated_feet = []
	model.set_wheel_hands(false)
	model.visible = true
	if tag.get_parent() != self:
		tag.reparent(self, false)
	tag.position = Vector3(0.0, 2.15, 0.0)


func _physics_process(delta: float) -> void:
	_take_new()
	if _offset == INF:
		return
	# The offset eases toward the target at up to 5% of the time going by:
	# the picture runs a touch fast or slow for a moment, never jumps.
	_offset = move_toward(_offset, _target, delta * 0.05)
	var now := Time.get_ticks_usec() / 1000000.0
	var s := _sample(now - _offset - DELAY)
	if s.is_empty():
		return
	# Late news: keep drawing where they'd got to and ease across. (On the
	# wall clock, as their states are: a step's `delta` is game time.)
	var wall := clampf(now - _drawn_at, 0.0, 0.25) if _drawn_at > 0.0 else delta
	_drawn_at = now
	var p: Vector3 = s.pos
	if _drawn != Vector3.INF:
		var jump := p + _err - (_drawn + _drawn_vel * wall)
		if jump.length() > EASE_FROM and jump.length() < SNAP:
			_err -= jump
		elif jump.length() >= SNAP:
			_err = Vector3.ZERO
	_err *= exp(-wall / EASE)
	s.pos = p + _err
	_drawn = s.pos
	_drawn_vel = s.vel
	visible = true
	if int(s.mode) == OnlineState.FOOT:
		_show_foot(s, delta)
	elif car != null:
		_show_car(s)
	_shown = s


## The latest state their game sent, if it's new, into the buffer.
func _take_new() -> void:
	var pkt: Variant = OnlineState.net().states.get(id)
	if not pkt is PackedByteArray:
		return
	var s := OnlineState.unpack(pkt)
	if s.is_empty() or float(s.t) <= _last_t:
		return
	_last_t = s.t
	var now := Time.get_ticks_usec() / 1000000.0
	var gap := now - float(s.t)
	# The smallest gap in each two seconds is the target (the fastest
	# packet's trip); the first sets the offset outright.
	_window_min = minf(_window_min, gap)
	if _offset == INF:
		_offset = gap
		_target = gap
	if now - _window_t > 2.0:
		_target = _window_min
		_window_min = INF
		_window_t = now
	elif gap < _target:
		_target = gap
	_buffer.append([float(s.t), s])
	while _buffer.size() > 30:
		_buffer.pop_front()


## Where they were at their time `t`: between the two states either side,
## or carried on from the last along its speed for a moment.
func _sample(t: float) -> Dictionary:
	if _buffer.is_empty():
		return {}
	while _buffer.size() > 2 and float(_buffer[1][0]) <= t:
		_buffer.pop_front()
	var a: Array = _buffer[0]
	if _buffer.size() == 1 or t <= float(a[0]):
		var s0: Dictionary = (a[1] as Dictionary).duplicate()
		var ahead := clampf(t - float(a[0]), 0.0, EXTRAPOLATE if int(s0.mode) == OnlineState.FOOT else EXTRAPOLATE_CAR)
		s0.pos = (s0.pos as Vector3) + (s0.vel as Vector3) * ahead
		return s0
	var b: Array = _buffer[1]
	var sa: Dictionary = a[1]
	var sb: Dictionary = b[1]
	if int(sa.mode) != int(sb.mode):
		return sb if t >= float(b[0]) else sa
	if t >= float(b[0]):
		var s1: Dictionary = sb.duplicate()
		var ahead := clampf(t - float(b[0]), 0.0, EXTRAPOLATE if int(s1.mode) == OnlineState.FOOT else EXTRAPOLATE_CAR)
		s1.pos = (s1.pos as Vector3) + (s1.vel as Vector3) * ahead
		return s1
	var span := maxf(0.001, float(b[0]) - float(a[0]))
	var u := clampf((t - float(a[0])) / span, 0.0, 1.0)
	var out: Dictionary = sb.duplicate()
	# Along a curve that leaves and arrives at the speeds they had (Hermite),
	# so a car going round a corner doesn't cut it between states.
	var p0: Vector3 = sa.pos
	var p1: Vector3 = sb.pos
	var m0: Vector3 = (sa.vel as Vector3) * span
	var m1: Vector3 = (sb.vel as Vector3) * span
	if p0.distance_to(p1) > SNAP:
		out.pos = p1 if u > 0.5 else p0
	else:
		var u2 := u * u
		var u3 := u2 * u
		out.pos = p0 * (2.0 * u3 - 3.0 * u2 + 1.0) + m0 * (u3 - 2.0 * u2 + u) + p1 * (-2.0 * u3 + 3.0 * u2) + m1 * (u3 - u2)
	out.rot = (sa.rot as Quaternion).slerp(sb.rot as Quaternion, u)
	out.vel = (sa.vel as Vector3).lerp(sb.vel as Vector3, u)
	for k: String in ["rpm", "throttle", "brake", "steer", "skid", "aim", "aim_pitch"]:
		if sa.has(k) and sb.has(k):
			out[k] = lerpf(float(sa[k]), float(sb[k]), u)
	return out


func _show_foot(s: Dictionary, delta: float) -> void:
	if car != null and model.get_parent() != self:
		_unseat() # (their car goes when the vehicle message comes)
	var yaw := (Basis(s.rot as Quaternion)).get_euler().y
	var turn := 0.0 if is_nan(_foot_yaw) else angle_difference(_foot_yaw, yaw) / maxf(delta, 0.0001)
	_foot_yaw = yaw
	global_transform = Transform3D(Basis(Vector3.UP, yaw), s.pos)
	var v: Vector3 = s.vel
	v.y = 0.0
	var spd := v.length()
	var facing := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var accel := (spd - _last_speed) / maxf(delta, 0.0001)
	_last_speed = spd
	var step := 0.0
	if float(s.aim) > 0.05 and spd > 0.1:
		var local := Basis(Vector3.UP, yaw).inverse() * v
		step = atan2(-local.x, -local.z)
	model.set_motion(spd, accel * signf(v.dot(facing) + 0.001), turn, step)
	model.aim = float(s.aim)
	model.aim_pitch = float(s.aim_pitch)
	model.crouch = 1.0 if s.crouch else 0.0


func _show_car(s: Dictionary) -> void:
	global_position = s.pos
	var xf := Transform3D(Basis(s.rot as Quaternion), s.pos)
	if car.global_position.distance_to(xf.origin) > SNAP:
		car.global_transform = xf
		car.reset_physics_interpolation()
	else:
		car.global_transform = xf
	car.net_velocity = s.vel
	car.rail_speed = (s.vel as Vector3).dot(-xf.basis.z)
	car.rail_decel = float(s.brake) * 6.0
	car.net_horn = bool(s.horn)
	car.handbrake_on = bool(s.handbrake)
	car.net_show(float(s.rpm), int(s.gear), float(s.throttle), float(s.brake), float(s.steer), float(s.skid), bool(s.limiter))
	if model.seated and model.get_parent() == car.seat:
		model.seated_steer = float(s.steer) / deg_to_rad(maxf(1.0, car.max_steer_degrees))
