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
## and traffic sees it and gives way. Nobody else can get into it. When
## they get out it stays where they left it, locked, until they're back in
## it (or leave another one somewhere).
##
## Each player's own town has their own things in it, so their car can turn
## up in the same place as one of yours (everyone's first car waits at the
## same spot outside the Visitor Centre): those pass through each other till
## they're clear (_ghost_from), instead of throwing yours across the lot.

## How far past the latest state they're carried on along their speed,
## when nothing new comes (s), before they're held where they are: a car
## keeps going the way it was (a second's worth), a person stops sooner.
const EXTRAPOLATE := 0.35
const EXTRAPOLATE_CAR := 1.0
## Further off than this from where they should be, they're put there
## rather than slid (m): a respawn, the jail, a long drop out.
const SNAP := OnlineTrack.SNAP
## The name tag: over the head, drawn out to this far (m).
const TAG_DISTANCE := 160.0

var id := 0
var info: Dictionary = {}
var model: HumanoidModel
var car: Car = null
## The look their model wears (refresh_info changes it when theirs does).
var _look: Dictionary = {}
## The car they last got out of, where they left it.
var parked: Car = null
var _parked_key := ""
## Cars of this town's theirs turned up inside: let through till clear.
var _through: Array[Car] = []
var _car_steps := 0 ## steps since their car was made or put somewhere new
var tag: Label3D

## The police chasing them, as their game sends it (OnlinePolice).
var police: OnlinePolice.Cars
## Their states, smoothed (OnlineTrack).
var _track := OnlineTrack.new(EXTRAPOLATE_CAR)
var _shown: Dictionary = {}
var _foot_yaw := NAN
var _last_speed := 0.0
var _shots := -1 ## their shot count last shown (OnlineState "shots"), -1 before any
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
	_look = look if look is Dictionary and not (look as Dictionary).is_empty() else PlayerLook.default_look()
	model.set_look(PlayerLook.copy(_look))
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
	tag.visible = OnlineSettings.get_value("name_tags")
	add_child(tag)
	add_to_group("online_settings")
	visible = false # till their first state comes
	refresh_vehicle()


func _exit_tree() -> void:
	if car != null and is_instance_valid(car):
		_let_go(car)
		car.queue_free()
	car = null
	_forget_parked()
	if police != null:
		police.clear()


## Their wanted level, shown on their tag: the police are after them.
func refresh_info(peer_info: Dictionary) -> void:
	# A new look (they changed in the wardrobe, or the server sent theirs).
	var look: Variant = peer_info.get("look", {})
	if look is Dictionary and not (look as Dictionary).is_empty() and look != _look and model != null:
		_look = look
		model.set_look(PlayerLook.copy(look))
	info = peer_info
	var w := int(info.get("wanted", 0))
	tag.text = str(info.get("name", "Islander")) + ("  " + "★".repeat(w) if w > 0 else "")


## They got into a car, or out: their car made (or let go), their body put
## in its seat or back on its feet.
func refresh_vehicle() -> void:
	var desc: Dictionary = info.get("vehicle", {})
	var key := "" if desc.is_empty() else "%s|%s|%s|%s|%s|%s" % [desc.get("plate", ""), desc.get("model", ""), desc.get("paint", ""), desc.get("livery", ""), desc.get("unit", 0), desc.get("parts", [])]
	if key == _vehicle_key:
		return
	_vehicle_key = key
	if car != null:
		_unseat()
		_leave_parked()
	if desc.is_empty():
		return
	if parked != null and is_instance_valid(parked) and key == _parked_key:
		car = parked # back into the one they left
		parked = null
		_get_in(desc)
		return
	car = Car.new()
	var m := str(desc.get("model", "civique"))
	car.model_id = m if CarModels.has_model(m) else "civique"
	var paint: Variant = desc.get("paint", Color.WHITE)
	car.paint = paint if paint is Color else Color.WHITE
	car.livery = str(desc.get("livery", ""))
	car.unit = int(desc.get("unit", 0))
	car.plate = str(desc.get("plate", "")).left(8)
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
	_get_in(desc)


func _get_in(desc: Dictionary) -> void:
	_car_steps = 0
	_parked_key = _vehicle_key
	car.driver = self
	if str(desc.get("seat", "drive")) == "drive":
		_seat_in(car)
	else:
		model.visible = false # (a passenger: kept out of sight for now)


## Out of their car: it stays there, off, on its handbrake, locked.
func _leave_parked() -> void:
	_forget_parked()
	parked = car
	car = null
	parked.driver = null
	parked.net_velocity = Vector3.ZERO
	parked.rail_speed = 0.0
	parked.rail_decel = 0.0
	parked.net_horn = false
	parked.handbrake_on = true
	parked.net_show(0.0, 1, 0.0, 0.0, 0.0, 0.0, false)


func _forget_parked() -> void:
	if parked != null and is_instance_valid(parked):
		_let_go(parked)
		parked.queue_free()
	parked = null


## Their car made, or put somewhere new, on top of cars of this town's:
## those and it let through each other, until they're apart. Looked for in
## the first steps only: driving into you is still driving into you.
func _ghost_from() -> void:
	var theirs := car if car != null else parked
	if theirs == null or not is_instance_valid(theirs):
		_through.clear()
		return
	if car != null and _car_steps < 10 and not _shown.is_empty():
		_car_steps += 1
		for c: Car in Car.all:
			if c != theirs and not c.net_puppet and not _through.has(c) and c.is_inside_tree() and _touching(theirs, c):
				_through.append(c)
				c.pass_through(theirs, true)
	for i in range(_through.size() - 1, -1, -1):
		var c := _through[i]
		if not is_instance_valid(c):
			_through.remove_at(i)
		elif not _touching(theirs, c):
			c.pass_through(theirs, false)
			_through.remove_at(i)


## Their car's going: nothing's let through it any more.
func _let_go(theirs: Car) -> void:
	for c in _through:
		if is_instance_valid(c):
			c.pass_through(theirs, false)
	_through.clear()


## Two cars in the same space, near enough (their plans, a hand's width over).
static func _touching(a: Car, b: Car) -> bool:
	if absf(a.global_position.y - b.global_position.y) > 3.0:
		return false
	var la := float(a.shape.get("length", 4.6))
	var lb := float(b.shape.get("length", 4.6))
	if a.global_position.distance_squared_to(b.global_position) > (la + lb) * (la + lb):
		return false
	return not Geometry2D.intersect_polygons(_plan(a), _plan(b)).is_empty()


static func _plan(c: Car) -> PackedVector2Array:
	var hl := float(c.shape.get("length", 4.6)) * 0.5 + 0.1
	var hw := float(c.shape.get("width", 1.8)) * 0.5 + 0.1
	var out := PackedVector2Array()
	for k: Vector2 in [Vector2(-hw, -hl), Vector2(hw, -hl), Vector2(hw, hl), Vector2(-hw, hl)]:
		var p := c.global_transform * Vector3(k.x, 0.0, k.y)
		out.append(Vector2(p.x, p.z))
	return out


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
	var net := OnlineState.net()
	var pkt: Variant = net.states.get(id)
	if pkt is PackedByteArray:
		_track.push(OnlineState.unpack(pkt))
	if police == null:
		police = OnlinePolice.Cars.new(get_parent())
	police.take(net.extras.get(id), _here())
	police.step(delta)
	var s := _track.sample(delta, _carry_on)
	if s.is_empty():
		return
	visible = true
	if int(s.mode) == OnlineState.FOOT:
		_show_foot(s, delta)
	elif car != null:
		_show_car(s)
	_shown = s
	_ghost_from()


## How long a state of theirs is carried on: a person stops sooner than a car.
func _carry_on(s: Dictionary) -> float:
	return EXTRAPOLATE if int(s.mode) == OnlineState.FOOT else EXTRAPOLATE_CAR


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
	# What's in their hands: the weapon, a jar held back, a reload, and a
	# kick (or a jar thrown) for each shot since the last state shown.
	model.weapon_id = str(s.get("weapon", "islander"))
	model.throw_hold = bool(s.get("throw_hold", false))
	model.hand_empty = bool(s.get("hand_empty", false))
	var r := float(s.get("reload", -1.0))
	model.reload = r if r >= 0.0 else -1.0
	var shots := int(s.get("shots", -1))
	if shots >= 0:
		if _shots >= 0 and shots != _shots:
			model.recoil()
		_shots = shots


func _show_car(s: Dictionary) -> void:
	global_position = s.pos
	var xf := Transform3D(Basis(s.rot as Quaternion), s.pos)
	if car.global_position.distance_to(xf.origin) > SNAP:
		car.global_transform = xf
		car.reset_physics_interpolation()
		_car_steps = 0
	else:
		car.global_transform = xf
	car.net_velocity = s.vel
	car.rail_speed = (s.vel as Vector3).dot(-xf.basis.z)
	car.rail_decel = float(s.brake) * 6.0
	car.net_horn = bool(s.horn)
	car.handbrake_on = bool(s.handbrake)
	car.net_show(float(s.rpm), int(s.gear), float(s.throttle), float(s.brake), float(s.steer), float(s.skid), bool(s.limiter))
	if car.police is PoliceGear and int((car.police as PoliceGear).mode) != int(s.get("lights", 0)):
		(car.police as PoliceGear).set_mode(int(s.get("lights", 0)))
	if model.seated and model.get_parent() == car.seat:
		model.seated_steer = float(s.steer) / deg_to_rad(maxf(1.0, car.max_steer_degrees))


## Where this game's own player is (police are drawn near them only).
func _here() -> Vector3:
	var scene := get_tree().current_scene
	var p := scene.get("player") as Node3D if scene != null else null
	return p.global_position if p != null else global_position


## Settings, Online: name tags shown or not.
func online_settings_changed() -> void:
	if tag != null:
		tag.visible = OnlineSettings.get_value("name_tags")
