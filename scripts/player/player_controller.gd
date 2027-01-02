class_name PlayerController
extends CharacterBody3D
## The player on foot: walk, run, turn, bump into things.
##
## Movement is relative to the camera, so "forward" is always into the
## screen. Controls are tight, for chases and paintball fights: you move
## the way you push straight away (no turning circle, no slowing to turn
## round), starts and stops take a few hundredths of a second, and the body
## snaps round to face the way you're going. Speed still eases in over a
## few frames, so the stride never pops. Physics interpolation (Project
## Settings) keeps it smooth on screens faster than the 60 Hz physics.
##
## Holding Aim raises a paintball marker over the shoulder: the person
## faces whatever is under the crosshair and walks, strafes or backs up
## at a steadier pace without turning away from it.
##
## The Fire input, while aiming, fires the marker (PaintMarker: the
## hopper, reloads, spread). Each shot kicks the view (CameraRig.kick),
## jolts the marker back (HumanoidModel.recoil) and taps the controller
## (Rumble). Hits on the player go to BodyPaint's meter: eight and they're
## out (hands up, marker down, `is_out()`), and it drains once they're out
## of the fire for a moment.
##
## Dodge (Space, or B on a controller) rolls a few metres the way you're
## pushing (straight ahead with no push), aiming or not: out of a line of
## fire, round a corner, behind a car. No firing mid-roll, and a short
## breather before the next one, so it's a move, not a way to travel.
##
## Crouch (Ctrl, or a click of the left stick) toggles down behind
## something: a slow crouch-walk, the head under a car's roofline and the
## hits box with it (the capsule comes down), so an officer can't see you
## over a cruiser's bonnet (Officer aims at `aim_height()`). Aiming still
## works crouched. Running or rolling stands you up.
##
## In a car the player drives (no shooting) or rides in the passenger seat
## (PassengerSeat): hold Aim to lean out of the window, Fire to shoot, at
## the passenger's half fire rate and wider spread. Switch seats while
## stopped (main.gd).
##
## Height comes from a downward ray against the GROUND layer instead of floor
## physics, so curbs are stepped up smoothly and never catch the capsule.
## Walls, poles and cars are on SOLID and block normally.

@export_group("Speeds (m/s)")
@export var stroll_speed := 1.0 ## stick barely tilted
@export var walk_speed := 1.9 ## a brisk walk, keyboard or full stick
@export var run_speed := 5.8 ## hold Run
@export_group("Feel")
@export var accel := 55.0 ## m/s² speeding up or changing direction
@export var decel := 70.0 ## m/s² stopping when you let go
@export var turn_time := 0.045 ## seconds for the body to swing round to the way you're moving
@export_group("Aiming")
@export var aim_speed := 2.6 ## walking while aiming (m/s)
@export var aim_run_speed := 3.8 ## holding Run while aiming: a jog
@export_range(0.3, 1.0) var aim_back_factor := 0.8 ## backing up is this much slower
@export var aim_turn_time := 0.03 ## seconds to swing round onto the target
## Firing without aiming (hip fire): how long the body keeps facing the
## crosshair after the last pull, so a burst stays pointed the same way.
@export var hip_hold := 1.0
@export var hip_turn_time := 0.06 ## swinging round to the crosshair from the hip
@export_group("")
@export var gravity := 20.0
@export var step_height := 0.4 ## tallest step the player walks straight up
## This player's paint (one of PaintWeapons.COLOURS, chosen in the character
## creator and saved with the look: PlayerLook "paint").
@export var paint_colour := Color(0.0, 0.8, 0.72) # teal

## Painted out (BodyPaint): by is who did it. Whatever decides what comes
## next (an event's respawn, the Wanted piece) listens and calls
## `body_paint.revive()`.
signal went_out(by: Node)

## How far up the marker comes when firing from the hip (0..1 of the raise).
const HIP_RAISE := 0.85
## The dodge roll: s it lasts, m/s at the start and at the end (about 3.5 m
## in all), and s after one before the next.
const ROLL_TIME := 0.62
const ROLL_SPEED := 7.6
const ROLL_END_SPEED := 3.2
const ROLL_COOLDOWN := 0.35
## Crouched: walking (m/s) and the capsule's height and middle (m; standing
## it's the scene's 1.5 at 1.05).
const CROUCH_SPEED := 1.3
const CROUCH_CAPSULE := Vector2(1.05, 0.82)

## Set by main.gd. Movement uses its yaw.
var camera_rig: CameraRig
## When false the player ignores input (menus, sitting in a car).
var input_enabled := true:
	get:
		return input_enabled and not GamePause.held() # (online, a menu's up)
## Current ground speed (m/s).
var speed := 0.0
## 0..1, how much of a run this is (the camera widens its view with it).
var run_amount := 0.0
## True while Aim is held.
var aiming := false
## 0..1, eased in and out with aiming (the camera moves to the shoulder with it).
var aim_amount := 0.0
## What the crosshair is on, in the world, while aiming.
var aim_point := Vector3.ZERO
## Firing from the hip (Fire without Aim): the marker comes up low, the body
## turns to the crosshair, and shots go wide (PaintMarker.HIP_SPREAD), but
## you keep your full walking and running speed and the camera stays back.
var hip_firing := false
var _hip_left := 0.0

## The car being driven (or ridden in), or null on foot.
var vehicle: Car = null
## Riding in `vehicle`'s passenger seat rather than driving it.
var passenger := false
## The seat when a passenger (PassengerSeat), else null.
var passenger_seat: PassengerSeat
## Holds the trigger off (the weapon wheel is open).
var fire_blocked := false
## Reload held off (X is also the winch's key on foot: Main, WinchHand).
var reload_blocked := false
## The paintball marker (trigger, hopper, reloads).
var marker: PaintMarker
## Shots fired so far (sent online, so others see each one: OnlineState).
var shots := 0
## Paint and hits on this player.
var body_paint: BodyPaint

@onready var model: HumanoidModel = $Model

var _fall_speed := 0.0
var _ground_query: PhysicsRayQueryParameters3D
var _move := Vector3.ZERO ## planar velocity we're trying to make
var _yaw_vel := 0.0
var _last_moved := Vector3.ZERO
## Scripted play for the checks (tools/gunfight_check.gd), only while
## input_enabled is false: a push (world, length up to 1), where to aim
## (INF: not aiming), the trigger, and a dodge (taken once).
var bot_wish := Vector3.ZERO
var bot_aim := Vector3.INF
var bot_fire := false
var bot_dodge := false
var _roll_t := -1.0 ## s into a roll, or -1
var _roll_dir := Vector3.FORWARD
var _roll_cool := 0.0
## Crouched (toggled by "crouch").
var crouching := false
var bot_crouch := false
var _capsule: CapsuleShape3D
var _capsule_stand := Vector2(1.5, 1.05)
@onready var _collision: CollisionShape3D = $Collision


## The group the player is in, so anything can find them wherever they are
## in the tree (in a car they're moved under its seat, so a node path from
## the scene breaks).
const GROUP := "player"
## Game seconds, advanced every frame, driving or not (stops while the
## game's paused): what crimes and self-defence are timed on (main.gd).
static var clock := 0.0


func _ready() -> void:
	add_to_group(GROUP)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_ground_query = PhysicsRayQueryParameters3D.new()
	_ground_query.collision_mask = Layers.GROUND
	marker = PaintMarker.new()
	marker.name = "PaintMarker"
	marker.shooter = self
	add_child(marker)
	body_paint = BodyPaint.new()
	body_paint.name = "BodyPaint"
	body_paint.model = model
	body_paint.soft_police = true
	body_paint.went_out.connect(func(by: Node) -> void: went_out.emit(by))
	body_paint.took_hit.connect(_on_took_hit)
	add_child(body_paint)
	marker.fired.connect(_on_fired)
	marker.hit_confirmed.connect(_on_hit_confirmed)
	# Its own capsule, so crouching changes only this one.
	_capsule = (_collision.shape as CapsuleShape3D).duplicate()
	_collision.shape = _capsule
	_capsule_stand = Vector2(_capsule.height, _collision.position.y)


func _physics_process(delta: float) -> void:
	if passenger:
		_ride(delta)
		return
	var wish := Vector3.ZERO
	var running := false
	if input_enabled:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var yaw := camera_rig.yaw if camera_rig != null else rotation.y
		var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		wish = right * input.x - forward * input.y # input.y is negative for forward
		running = Input.is_action_pressed("run")
	else:
		wish = bot_wish.limit_length(1.0)
	if model.climbing():
		# Getting out of a car: wait till they're out.
		wish = Vector3.ZERO
		running = false
	var bot_aiming := not input_enabled and bot_aim != Vector3.INF
	# Crouch: toggled; running, rolling or getting painted out stands you up.
	if input_enabled:
		if InputMap.has_action("crouch") and Input.is_action_just_pressed("crouch"):
			crouching = not crouching
	else:
		crouching = bot_crouch
	if running and wish.length() > 0.2 or is_out() or model.climbing():
		crouching = false
	# The dodge roll.
	_roll_cool = maxf(0.0, _roll_cool - delta)
	var dodge := Input.is_action_just_pressed("dodge") if input_enabled else bot_dodge
	bot_dodge = false
	if _roll_t < 0.0 and _roll_cool <= 0.0 and not is_out() and dodge and not model.climbing():
		_roll_dir = wish.normalized() if wish.length() > 0.2 else Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
		_roll_t = 0.0
		crouching = false
		Rumble.pulse(0.0, 0.3, 0.08)
	var rolling := _roll_t >= 0.0
	if rolling:
		_roll_t += delta
		if _roll_t >= ROLL_TIME:
			_roll_t = -1.0
			_roll_cool = ROLL_COOLDOWN
			rolling = false
			_move = _roll_dir * ROLL_END_SPEED
	# Out, the marker's down: no aiming until you're back in.
	aiming = ((input_enabled and camera_rig != null and Input.is_action_pressed("aim")) or bot_aiming) and not is_out()
	aim_amount = move_toward(aim_amount, 1.0 if aiming else 0.0, delta / 0.12)
	var fire_held := input_enabled and camera_rig != null and Input.is_action_pressed("fire") and not is_out()
	if fire_held and not aiming:
		_hip_left = hip_hold
	else:
		_hip_left = maxf(0.0, _hip_left - delta)
	hip_firing = not aiming and _hip_left > 0.0
	var aim_yaw := rotation.y
	if aiming or hip_firing:
		aim_point = bot_aim if bot_aiming else camera_rig.aim_point(self)
		var to := aim_point - global_position
		to.y = 0.0
		# Something right at our feet: keep facing the way the camera looks.
		aim_yaw = atan2(-to.x, -to.z) if to.length() > 1.0 or camera_rig == null else camera_rig.yaw

	var amount := minf(1.0, wish.length())
	var target_speed := 0.0
	if amount > 0.05:
		# A light touch on the stick strolls; full tilt walks; Run runs.
		target_speed = lerpf(stroll_speed, walk_speed, smoothstep(0.2, 0.85, amount))
		if aiming:
			target_speed = lerpf(stroll_speed, aim_speed, smoothstep(0.2, 0.85, amount))
			if running:
				target_speed = lerpf(target_speed, aim_run_speed, amount)
			# Backing away from the target is slower than going at it.
			var ahead := wish.normalized().dot(Vector3(-sin(aim_yaw), 0.0, -cos(aim_yaw)))
			target_speed *= lerpf(1.0, aim_back_factor, clampf(-ahead, 0.0, 1.0))
		elif running:
			target_speed = lerpf(target_speed, run_speed, amount)
		if crouching:
			target_speed = minf(target_speed, lerpf(stroll_speed * 0.7, CROUCH_SPEED, smoothstep(0.2, 0.85, amount)))
	var goal: Vector3 = wish.normalized() * target_speed if amount > 0.05 else Vector3.ZERO

	# Head straight for the wanted velocity at a fixed rate: changes of
	# direction cut across instead of curving round, and a reversal at a run
	# goes through a stop in about a tenth of a second.
	var rate := accel if goal.length_squared() > 0.0001 else decel
	_move = _move.move_toward(goal, rate * delta)
	if rolling:
		var u := clampf(_roll_t / ROLL_TIME, 0.0, 1.0)
		_move = _roll_dir * lerpf(ROLL_SPEED, ROLL_END_SPEED, u * u)
		goal = _move

	# Face the way we're pushing (or still sliding, when stopping); aiming,
	# face the target whichever way we're going.
	var old_yaw := rotation.y
	var face := goal if goal.length_squared() > 0.0001 else _move
	if rolling and not aiming:
		face = _roll_dir
	if (aiming or hip_firing) and not (rolling and not aiming):
		var yr := Smooth.spring_angle(rotation.y, _yaw_vel, aim_yaw, aim_turn_time if aiming else hip_turn_time, delta)
		rotation.y = yr[0]
		_yaw_vel = yr[1]
	elif face.length_squared() > 0.0001:
		var yr := Smooth.spring_angle(rotation.y, _yaw_vel, atan2(-face.x, -face.z), turn_time, delta)
		rotation.y = yr[0]
		_yaw_vel = yr[1]
	else:
		_yaw_vel = 0.0

	velocity = _move
	move_and_slide()
	_follow_ground(delta)

	# Against a wall, keep only what we actually managed, so the legs don't
	# pump on the spot and a reversal off a wall starts from rest.
	var moved := get_real_velocity()
	moved.y = 0.0
	if get_slide_collision_count() > 0 and moved.length() < _move.length():
		_move = moved

	speed = moved.length()
	run_amount = clampf((speed - walk_speed) / maxf(0.1, run_speed - walk_speed), 0.0, 1.0) * (1.0 - aim_amount)
	var turn := angle_difference(old_yaw, rotation.y) / maxf(delta, 0.0001)
	var facing := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
	var accel_ahead := (moved - _last_moved).dot(facing) / maxf(delta, 0.0001)
	_last_moved = moved
	# Which way the legs go relative to the body: only aiming do they step
	# sideways or back; otherwise the body turns to face the way.
	var step_angle := 0.0
	if (aiming or hip_firing) and speed > 0.1:
		var local := global_basis.inverse() * moved
		step_angle = atan2(-local.x, -local.z)
	# From the hip the marker is held lower (part way up the raise); mid-roll
	# it's tucked in.
	model.aim = 0.0 if rolling else (1.0 if aiming else (HIP_RAISE if hip_firing else 0.0))
	_arm_model()
	if aiming or hip_firing:
		var chest := global_position + Vector3.UP * model.height * 0.8
		var d := aim_point - chest
		model.aim_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	model.set_motion(speed, accel_ahead, turn, step_angle)
	model.crouch = 1.0 if crouching and not rolling else 0.0
	_set_capsule(crouching and not rolling)

	# The marker: pull or hold Fire while aiming.
	marker.trigger = (input_enabled and not fire_blocked and Input.is_action_pressed("fire")) or (bot_aiming and bot_fire)
	if input_enabled and not reload_blocked and Input.is_action_just_pressed("reload"):
		marker.reload()
	# From the hip counts as ready to fire, with the hip's spread (aim_amount
	# stays low), and keeps the quiet top-up from starting mid-burst.
	marker.step(delta, not is_out() and not rolling, aiming or hip_firing, aim_amount, speed, aim_run_speed, PaintMarker.muzzle_of(model), aim_point)
	model.reload = marker.reload_progress() if marker.is_visible_reload() else -1.0


## What the model holds and how: the weapon in hand, a jar held back to
## throw, and whether there's another jar once this one's gone.
func _arm_model() -> void:
	model.weapon_id = str(marker.weapon.get("id", "islander"))
	model.throw_hold = marker.holding_throw
	model.hand_empty = marker.is_carried() and marker.ammo <= 0


## The capsule down for a crouch, back up standing (only when it changes).
func _set_capsule(low: bool) -> void:
	var want := CROUCH_CAPSULE if low else _capsule_stand
	if not is_equal_approx(_capsule.height, want.x):
		_capsule.height = want.x
		_collision.position.y = want.y


## How high an officer aims at the player (m above the feet): the chest,
## lower crouched.
func aim_height() -> float:
	return 1.25 - model.crouch_drop() * 0.9


func _follow_ground(delta: float) -> void:
	_ground_query.from = global_position + Vector3.UP * (step_height + 0.3)
	_ground_query.to = global_position + Vector3.DOWN * 5.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ground_query)
	if hit.is_empty():
		# Nothing below within reach: maybe we were put under the ground (a
		# teleport onto a hill). Look from well above and stand on it.
		_ground_query.from = global_position + Vector3.UP * 60.0
		var far := get_world_3d().direct_space_state.intersect_ray(_ground_query)
		if not far.is_empty() and float(far["position"].y) > global_position.y:
			global_position.y = float(far["position"].y)
			_fall_speed = 0.0
			return
		_fall(delta, -INF)
		return
	var ground_y: float = hit["position"].y
	if global_position.y <= ground_y + 0.01:
		# On the ground or at a step up (a curb): rise quickly but not instantly.
		global_position.y = lerpf(global_position.y, ground_y, minf(1.0, 25.0 * delta))
		_fall_speed = 0.0
	else:
		_fall(delta, ground_y)


func _fall(delta: float, floor_y: float) -> void:
	_fall_speed += gravity * delta
	global_position.y = maxf(floor_y, global_position.y - _fall_speed * delta)
	if global_position.y == floor_y:
		_fall_speed = 0.0


# --- paint ---------------------------------------------------------------------------------

## A shot went: the kick in the view, the marker back into the shoulder,
## a tap on the controller.
func _on_fired(kick_deg: float) -> void:
	shots += 1
	if camera_rig != null:
		camera_rig.kick(kick_deg * (0.6 if passenger else 1.0))
	model.recoil()
	var r: Array = marker.weapon.get("rumble", [])
	if r.size() == 3:
		Rumble.pulse(float(r[0]), float(r[1]), float(r[2]))


## A hit landed: a knock on the controller, and putting someone out pulls
## the view in for a beat under the whistle.
func _on_hit_confirmed(kind: String, out: bool, head: bool) -> void:
	if kind != "person":
		return
	if out:
		Rumble.pulse(0.3, 0.7, 0.16)
		if camera_rig != null:
			camera_rig.punch(4.0)
	else:
		Rumble.pulse(0.45 if head else 0.3, 0.15 if head else 0.0, 0.05)


## Hit: the view knocks, the controller thumps, a slap close up. (The
## body's flinch comes from PaintShots; the HUD's arrow from CombatHud.)
func _on_took_hit(_shooter: Node, value: int) -> void:
	# Painting them back for a while isn't a crime (main.gd).
	if _shooter != null and is_instance_valid(_shooter) and not _shooter.is_in_group("police"):
		_shooter.set_meta("painted_player_at", clock)
	if camera_rig != null and vehicle == null:
		camera_rig.jolt(0.45 + 0.15 * value)
	Rumble.pulse(0.2, 0.45 + 0.1 * value, 0.1)
	marker.play_sound(PaintSounds.slap(), -8.0)


## The roll's look: the body tucks and turns over once, the way it's
## going, round the hips. Drawn every frame from where the step has got to.
func _pose_roll() -> void:
	if _roll_t < 0.0:
		if model.tuck > 0.0:
			model.tuck = 0.0
		if model.transform != Transform3D.IDENTITY and vehicle == null:
			model.transform = Transform3D.IDENTITY
		return
	var u := clampf((_roll_t + Engine.get_physics_interpolation_fraction() * get_physics_process_delta_time()) / ROLL_TIME, 0.0, 1.0)
	# Down into a ball, over once, and up out of it.
	var tuck := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.78, 1.0, u))
	model.tuck = tuck
	var e := smoothstep(0.12, 0.85, u)
	var local := (global_basis.inverse() * _roll_dir)
	local.y = 0.0
	local = local.normalized() if local.length_squared() > 0.01 else Vector3.FORWARD
	# Over the way it's going: forward is -Z, so the axis is the side.
	var axis := local.cross(Vector3.UP).normalized()
	var k := model.height / 1.75
	# The tucked ball's middle, about half a metre up once the body's
	# dropped into it.
	var drop := 0.42 * k * tuck
	var pivot := Vector3.UP * 0.5 * k
	var turn := Basis(axis, -TAU * e)
	model.transform = Transform3D(Basis(), pivot) * Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(), -pivot + Vector3.DOWN * drop)


## True mid-roll.
func is_rolling() -> bool:
	return _roll_t >= 0.0


## A paintball hit (PaintShots): `value` hits (2 for a head shot).
func take_paint_hit(value: int, shooter: Node, point: Vector3) -> void:
	body_paint.take_hit(value, shooter, point, PaintShots.colour_of(shooter))


## Painted out: hands up, the marker can't fire.
func is_out() -> bool:
	return body_paint != null and body_paint.out


## For PaintShots: a hit here counts double.
func is_head_point(point: Vector3) -> bool:
	return body_paint.is_head_point(point)


## Paint off (the car wash's equivalent for a person: going home, the
## harbour, respawning). Hits and outs are body_paint.revive().
func clean_paint() -> void:
	body_paint.clear()


## Put the player somewhere (spawn, getting out of a car) and settle the camera.
func place(xform: Transform3D) -> void:
	global_transform = xform
	velocity = Vector3.ZERO
	speed = 0.0
	_move = Vector3.ZERO
	_last_moved = Vector3.ZERO
	_yaw_vel = 0.0
	_fall_speed = 0.0
	reset_physics_interpolation()


# --- cars -------------------------------------------------------------------------------------

## Sit in the driver's seat and take the wheel, or (`as_passenger`) in the
## passenger seat. `by_passenger_door`: to drive, in by the passenger's
## door and over the console.
func enter_vehicle(car: Car, as_passenger := false, by_passenger_door := false) -> void:
	vehicle = car
	passenger = as_passenger
	input_enabled = as_passenger
	# In mid-roll: the roll's over (or the seat would hold its pose).
	if _roll_t >= 0.0:
		_roll_t = -1.0
		model.tuck = 0.0
		model.transform = Transform3D.IDENTITY
	crouching = false
	model.crouch = 0.0
	_set_capsule(false)
	set_physics_process(as_passenger)
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	speed = 0.0
	run_amount = 0.0
	aiming = false
	aim_amount = 0.0
	model.aim = 0.0
	hip_firing = false
	_hip_left = 0.0
	var from := global_position
	if as_passenger:
		passenger_seat = PassengerSeat.of(car)
		passenger_seat.sit(self, model, marker)
		return
	if not car.crashed.is_connected(_on_car_crash):
		car.crashed.connect(_on_car_crash)
	reparent(car.seat, false)
	# The seat node marks the hip joint; the model's origin is at the feet.
	position = Vector3(0.0, -model.height / 1.75 * 0.93, 0.0)
	rotation = Vector3.ZERO
	reset_physics_interpolation()
	model.seated = true
	car.driver = self
	if by_passenger_door:
		var door := PassengerSeat.door_point(car)
		if from.distance_to(door) < 4.0:
			# Where the model would sit in the passenger's seat.
			var seat := PassengerSeat.of(car)
			var via := seat.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, -model.height / 1.75 * 0.93, 0.0))
			model.climb_in(from, door, via)
	elif from.distance_to(car.door_point()) < 4.0:
		model.climb_in(from, car.door_point())


## Your face when you hit something: shocked, then a straight face.
func _on_car_crash(jolt: float) -> void:
	if jolt >= 4.0 and model != null:
		model.react("shocked", 1.2, "unimpressed")


## Step out on the driver's side (or wherever there's room).
func exit_vehicle(world_parent: Node) -> void:
	if vehicle == null:
		return
	var car := vehicle
	if car.crashed.is_connected(_on_car_crash):
		car.crashed.disconnect(_on_car_crash)
	var spot := passenger_seat.exit_transform() if passenger else car.exit_transform()
	model.end_climb()
	var sat := model.global_transform
	_leave_seat()
	vehicle = null
	reparent(world_parent, false)
	model.seated = false
	model.seated_steer = 0.0
	model.seated_grips = []
	model.seated_feet = []
	model.set_wheel_hands(false)
	model.hide_head = false
	place(spot)
	collision_layer = Layers.CHARACTERS
	collision_mask = Layers.SOLID | Layers.VEHICLES | Layers.BOUNDARY | Layers.CARGO
	set_physics_process(true)
	input_enabled = true
	model.climb_out(sat, car)


var _held_for_climb := false


## Out of whichever seat (still in the car's tree until reparented).
func _leave_seat() -> void:
	if passenger:
		passenger_seat.leave()
		passenger_seat = null
		passenger = false
		aiming = false
		aim_amount = 0.0
	elif vehicle != null:
		if _held_for_climb:
			vehicle.controls_held = false
			_held_for_climb = false
		vehicle.driver = null


## Driver's seat to passenger seat or back (main.gd: stopped only).
func switch_seat() -> void:
	if vehicle == null:
		return
	var car := vehicle
	var to_passenger := not passenger
	var sat := model.global_transform
	_leave_seat()
	enter_vehicle(car, to_passenger)
	model.end_climb() # across the seats, not out and round
	model.climb_across(sat)


## Riding as a passenger: Aim leans out of the window, Fire shoots (the
## seat does the leaning, the pose and the fire rules: PassengerSeat).
func _ride(_delta: float) -> void:
	var seat := passenger_seat
	if seat == null:
		return
	var want := input_enabled and camera_rig != null and Input.is_action_pressed("aim") and not is_out()
	seat.wants_lean = want
	_arm_model()
	aiming = want and seat.lean > 0.5
	# The camera comes over the shoulder as the body comes out.
	aim_amount = seat.lean if want else move_toward(aim_amount, 0.0, _delta / 0.12)
	if camera_rig != null and seat.lean > 0.0:
		aim_point = camera_rig.aim_point(self, 150.0, [vehicle.get_rid()])
	seat.aim_at = aim_point
	seat.trigger = input_enabled and not fire_blocked and Input.is_action_pressed("fire")
	if input_enabled and Input.is_action_just_pressed("reload"):
		marker.reload()


func _process(_delta: float) -> void:
	clock += _delta
	_pose_roll()
	# The car waits for its driver to be in.
	var climbing := vehicle != null and not passenger and model.climbing()
	if climbing != _held_for_climb and vehicle != null:
		vehicle.controls_held = climbing
	_held_for_climb = climbing
	if vehicle != null and not passenger:
		model.seated_steer = vehicle.steer_angle / deg_to_rad(vehicle.max_steer_degrees)
		# Hands on the steering wheel and feet on the pedals, wherever this
		# car has them.
		var to_model := model.global_transform.affine_inverse() * vehicle.global_transform
		var grips: Array = []
		for p: Vector3 in vehicle.steering_grips():
			grips.append(to_model * p)
		model.seated_grips = grips
		model.set_wheel_hands(not grips.is_empty())
		var feet: Array = []
		for p: Vector3 in vehicle.pedal_points():
			feet.append(to_model * p)
		model.seated_feet = feet
