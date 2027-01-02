class_name HumanoidModel
extends Node3D
## A person: one skinned mesh on a small skeleton, with a procedural walk.
##
## Real adult proportions. The body is put together from the people's kit
## (PeopleKit, modelled in Blender) as a single mesh on the skeleton
## BodyBuilder makes, so each person is one draw call whatever they wear. Used for the player now and pedestrians later:
## give each one a different look with set_appearance() before adding it to
## the scene, then call set_motion() every physics frame. Faces -Z, feet at y = 0.
##
## The walk is driven by speed, not by a fixed clip: cadence and stride are
## worked out so the feet roughly keep pace with the ground, and it blends
## smoothly from standing, to a stroll, to a walk, to a run.

@export var height := 1.75
@export var skin := Color(0.87, 0.69, 0.57)
@export var hair := Color(0.23, 0.16, 0.11)
@export var top := Color(0.66, 0.16, 0.13) ## jacket: red, so the player reads against grey streets
@export var under := Color(0.82, 0.8, 0.74) ## shirt showing at the collar
@export var bottom := Color(0.21, 0.25, 0.34) ## trousers
@export var shoes := Color(0.16, 0.12, 0.1)
@export_range(0.85, 1.2) var build := 1.0 ## shoulder and chest width
@export_enum("Short", "Long", "Close-cropped") var hair_style := 0
@export var hat := Color(0, 0, 0, 0) ## knit hat colour; alpha 0 = no hat
## What they're wearing (see Outfit). When empty, the colours above make a
## jacket, jeans and sneakers (and a toque if the hat colour is set).
var outfit: Dictionary = {}
## Extras on the face: "sideburns" (true) and "shades" (the lenses' colour:
## aviators). Tenner has both (GarageTest); nobody else yet.
## Extras on top of the colours: the kit body ("body", PeopleKit.BODIES;
## everyone is from the kit), facial hair, glasses, sideburns, shades.
var face_extras: Dictionary = {"body": "man"}
## Hide beyond this many metres from the camera (0 = always draw). Handy for crowds.
@export var draw_distance := 0.0
## Past this from the camera (m), posed every third frame.
const FAR_POSE := 40.0
var _held_dt := 0.0
var _held_frames := 0
## Armour plates worn (0..3), shown as a plate carrier: set with
## set_armour_plates (BodyPaint does, as plates are bought and broken).
var armour_plates := 0
## The painted faces (tools/make_faces.py, in its order).
const EXPRESSIONS := ["neutral", "smile", "laugh", "smirk", "worried", "angry", "shocked", "unimpressed"]
var expression := "neutral"
## The face they go back to after a reaction (react()).
var rest_face := "neutral"
var _react_id := 0
## Splats are kept in the mesh's rest frame: a kit mesh is 1.75 m tall
## whatever the person's height, so they're scaled by this (BodyPaint).
var rest_scale := 1.0

const LEG := 0.9 # hip to sole, metres, for a 1.75 m person
## The crouch: the thighs forward, the knees bent (radians), how far the
## hips come down for that (m, 1.75 m person) and the back over a little.
## Thigh and shin about equal, so 1.0 and 1.75 put the feet under the hips
## and the hips about a third of a metre down.
const CROUCH_THIGH := 1.0
const CROUCH_KNEE := 1.75
const CROUCH_DROP := 0.34
const CROUCH_LEAN := 0.32

## Sitting (driving): a fixed seated pose with hands on the wheel.
var seated := false
## With `seated`: sitting on the ground instead of a seat, legs out in
## front and hands back on the ground behind (someone knocked down, being
## seen to by a paramedic). The owner lowers the model so the hips touch the
## ground (`ground_sit_drop`).
var ground_sit := false
## -1..1 steering, so the hands follow the wheel while seated.
var seated_steer := 0.0
## While seated, where the hands hold the steering wheel: [left grip, right
## grip, wheel hub], in this model's own space. Empty: a fixed driving pose.
var seated_grips: Array = []
## Seated in a passenger seat, leaning out of the window to shoot
## (PassengerSeat): 0 sitting, 1 sitting up on the window sill with the
## upper body out, turned toward the aim, marker up. The model is moved
## onto the sill by PassengerSeat; this bends the body.
var seated_lean := 0.0
## Which window: 1 the right (the passenger's side), -1 the left.
var seated_side := 1.0
## Where the aim is, as a turn from straight ahead (radians, left
## positive), for the lean's twist; `aim_pitch` is up and down.
var seated_aim_yaw := 0.0
## While seated, where the feet rest: [left, right] ankle points in this
## model's own space. Empty: legs at right angles.
var seated_feet: Array = []
## Shrink the head away, for the driver's-seat view: the camera sits where
## the eyes are, so the body (hands on the wheel) stays in view without the
## inside of the head in the way.
var hide_head := false

## Which way they're stepping, relative to the way they face (radians, 0
## ahead, positive to the left, PI straight back): strafing and backing up
## while aiming. Set it with set_motion every physics frame.
var move_angle := 0.0
## 0..1, how far into the aiming pose (both hands up on a marker, upper
## body on target). Eased on its own, so it can simply be set to 0 or 1.
var aim := 0.0
## Aim up (positive) or down, radians.
var aim_pitch := 0.0
## 0..1: hands up (painted out of a paintball game: "you just stand there,
## painted, looking annoyed"). Eased on its own; overrides the arms.
var hands_up := 0.0
## 0..1: curled up in a ball, knees to the chest and arms round the shins
## (the dodge roll: PlayerController turns the tucked body over). Set
## straight, not eased; overrides the whole pose.
var tuck := 0.0
## 0..1: crouched behind something (knees bent, hips down, back over a
## little), walking or still. Eased on its own, so it can simply be set
## to 0 or 1. `crouch_drop()` is how far down the head has come.
var crouch := 0.0
var _crouch_t := 0.0
## 0..1 through a reload while one is being shown (the left hand fetches a
## pod from the belt and pours it into the hopper), or -1. Brings the
## marker up to a low ready while it plays, even when not aiming.
var reload := -1.0
## Which weapon is in hand (a PaintWeapons id: MarkerModel builds each,
## and says where it's held and how it's reloaded).
var weapon_id := "islander"
## The marker in hand has a scope: the Farmhand (what older callers set).
var scoped := false:
	set(v):
		scoped = v
		if v:
			weapon_id = "farmhand"
		elif weapon_id == "farmhand":
			weapon_id = "islander"
## A throwable held back, wound up to throw (PaintMarker.holding_throw).
var throw_hold := false
## Nothing left to throw: the hand's empty once this one's gone.
var hand_empty := false
## What the hands are busy with (blended in and out, a prop in hand where
## there is one: HandProps). Standing or seated:
##   "radio"        talking into the shoulder mic, head turned to it
##   "notepad"      writing in a notebook (paperwork, the report)
##   "phone"        looking at a phone in both hands (the overtime)
##   "call"         a phone to the ear (the union rep)
##   "arms_crossed"
## Standing only (the legs are part of it):
##   "kneel"        down on one knee, the right hand out to `task_at`
##   "rinse"        down on one knee, a spray bottle at `task_at`
##   "hose_drag"    a hose over the right shoulder, leaning into it
##   "hose"         the nozzle in both hands: braced and aimed at
##                  `task_at`, or held low (INF) at the ready
var task := ""

## A foot came down (0 left, 1 right) at `at` (world x and z; y isn't the
## ground's), `run` 0 walking to 1 running, `shuffle`
## a foot put back under them standing. Footsteps listen for it.
signal stepped(side: int, at: Vector3, run: float, shuffle: bool)

## Where the task is aimed (world): the patient, what the hose is on.
var task_at := Vector3.INF

var skeleton: Skeleton3D
var mesh_instance: MeshInstance3D
var _rest: Array[Vector3] = []

var _phase := 0.0
var _speed := 0.0 # smoothed
var _target_speed := 0.0
var _accel := 0.0 # smoothed, m/s per second along facing
var _turn := 0.0 # smoothed, radians per second
var _target_accel := 0.0
var _target_turn := 0.0
var _t := 0.0
var _k := 1.0 # scale factor for height
var _stride := 0.0 # 0..1, how much the legs are stepping; outlasts the speed on a stop so the last step lands
var _lean := 0.0 # torso pitch from speeding up and slowing down, on a bouncy spring
var _lean_vel := 0.0
var _sink := 0.0 # hips lowered by a hard stop or a start, on a bouncy spring
var _sink_vel := 0.0
var _move_dir := Vector2(0.0, 1.0) # smoothed move_angle as (sin, cos), so it never spins the long way
var _backward := false # stepping backward: the walk runs in reverse
var _hip_yaw := 0.0 # lower body turned toward a sideways step
# The feet, planted on the ground while they carry the weight (so they
# don't skate) and stepped to where the body will be over them next.
# World x and z; the ankle's height above the ground in y.
var _feet_ok := false
var _foot_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # where a planted foot is (flat, the ankle over it)
var _foot_yaw: Array[float] = [0.0, 0.0] # the way each foot points (world yaw)
var _swing: Array[float] = [-1.0, -1.0] # -1 planted; else how far through its step (0..1)
var _shuffling: Array[bool] = [false, false] # the step is a shuffle at a stand, timed, not the walk's
var _lift_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # where the step left from (the ankle)
var _lift_yaw: Array[float] = [0.0, 0.0]
var _lift_body: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # where the body was then
var _lift_pitch: Array[float] = [0.0, 0.0]
var _lift_duty: Array[float] = [0.6, 0.6]
var _last_phi: Array[float] = [0.0, 0.0]
var _duty := 0.6 # share of a cycle a foot is down
var _vel := Vector3.ZERO # world, where the body's going (smoothed)
var _last_pos := Vector3.INF
var _hip_fix := 0.0 # hips lowered so the legs reach the planted feet
# Turning: how fast the body's turning (rad/s, left +, measured off the body
# itself, so it works whoever moves it), and the hips held back toward the
# planted feet (radians, the body's frame) while the shoulders lead.
var _spin := 0.0
var _spin_now := 0.0 # the same, barely smoothed: a quick turn that's over reads 0 here first
var _last_yaw := INF
var _plant_lag := 0.0
var _plant_lag_goal := 0.0
# The way the body's drawn facing (world yaw): it follows the owner's
# turn at a person's pace (TURN_RATE), however fast that is, and the hips
# (the root bone, so the whole body) are turned back by the difference.
var _face_yaw := INF
var _face_lag := 0.0 # the body's yaw less _face_yaw (radians): the drawn body is this far behind
# How far past its reach a planted foot's been left (0 .. 1): the stick
# thrown back or round, the body goes off it. The step hurries on it.
var _stretch := 0.0
var _crossed := 0.0 # how far a planted foot's on the other's side of the body (m)
var _square := 0.0 # the hips turned (radians, skeleton space) to keep each foot on its own side
# The foot in the air: where it was last frame (world; y the ankle's height
# before the arc), the same from the body, its yaw, and how far through
# the step it was, so a landing spot that moves (the stick's thrown round)
# bends the step from where the foot is instead of jumping it there.
var _swing_w: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _swing_r: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _swing_yaw: Array[float] = [0.0, 0.0]
var _swing_e: Array[float] = [0.0, 0.0]
# (Kept, not made each frame.)
var _leg_ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _leg_pitches: Array[float] = [0.0, 0.0]
var _leg_yaws: Array[float] = [0.0, 0.0]
var _leg_targets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _leg_bases: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _stopping := false # no new steps: the one in the air comes down and that's it
var _aim_t := 0.0 # smoothed aim
var _aim_pitch := 0.0
var _gun_yaw := 0.0 # leaning out of a window: the marker's turn from straight ahead
var _marker: MeshInstance3D # made the first time they aim
var _pod: MeshInstance3D # the paint pod in the left hand, on a reload
var _reload_t := 0.0 # eased weight of the reload pose
var _hands_t := 0.0 # smoothed hands_up
var _recoil := 0.0 # on a shot the marker jolts back and up, on a spring, and settles
var _recoil_vel := 0.0
var _recoil_roll := 0.0 # and rolls a little, a different way each shot
var _pump_t := -1.0 # s since the shot the Farmhand's pump is being worked for, or -1
var _pump: MeshInstance3D # the Farmhand's fore-end, slid back to pump
var _wind_t := 0.0 # eased weight of a throwable held back
var _throw_u := -1.0 # 0..1 through a throw's follow-through, or -1
var _pod_kind := "" # what _pod is showing: "pod" or "bomb"
var _flinch := Vector2.ZERO # x: chest tipped back (+) or forward, y: rolled, on a bouncy spring
var _flinch_vel := Vector2.ZERO
var _flinch_head := 0.0 # a head hit snaps the head back too
var _task_now := "" # the task being shown (task, once the last one has eased out)
var _task_t := 0.0 # its eased weight
var _props: Array[MeshInstance3D] = [null, null] # in the left and right hands
var _tip := Transform3D.IDENTITY # the business end of the right hand's prop (skeleton space)
var _hose_pts: Array[Vector3] = [] # where a held hose runs over the body (skeleton space)
# Getting into or out of a seat (climb_in, climb_out): -1 not climbing,
# else 0 standing at the door .. 1 sat down.
var _climb_u := -1.0
var _climb_dir := 0.0 # +1 getting in, -1 getting out
var _climb_walk := 0.0 # s left of the walk to the door first
var _climb_from := Vector3.ZERO # where that walk starts (the seated frame)
var _climb_door := Vector3.ZERO # the spot at the door (the seated frame)
var _climb_seat := Transform3D.IDENTITY # the seated frame, in the parent's space
var _climb_yaw0 := 0.0 # the way they face standing at the door (the seated frame)
var _climb_car: Node3D = null # whose door they open (Car.set_door), if it has them
var _climb_car_side := 0.0


func _ready() -> void:
	_build()


## How far down to move the model for `ground_sit`, so the hips are on
## the ground (m, negative).
func ground_sit_drop() -> float:
	return -LEG * _k + 0.1


## Both hands closed, on a steering wheel (the player at the wheel, seen
## from the driver's seat): the kit's gripping hands instead of relaxed
## ones. The mesh is rebuilt once each way (the kit keeps both).
func set_wheel_hands(on: bool) -> void:
	if bool(face_extras.get("wheel", false)) == on:
		return
	face_extras["wheel"] = on
	if mesh_instance != null:
		_put_mesh()


## Pick colours before the model is added to the tree.
func set_appearance(appearance: Dictionary) -> void:
	skin = appearance.get("skin", skin)
	hair = appearance.get("hair", hair)
	top = appearance.get("top", top)
	under = appearance.get("under", under)
	bottom = appearance.get("bottom", bottom)
	shoes = appearance.get("shoes", shoes)
	height = appearance.get("height", height)
	build = appearance.get("build", build)
	hair_style = appearance.get("hair_style", hair_style)
	hat = appearance.get("hat", hat)
	outfit = appearance.get("outfit", outfit)
	for key: String in ["sideburns", "shades", "body", "facial_hair", "glasses", "carry"]:
		if appearance.has(key):
			face_extras[key] = appearance[key]
	if appearance.has("body"):
		build = float(PeopleKit.info(appearance["body"])["build"])


## Change the face (one of EXPRESSIONS): free, any time, on a person from
## the kit (PeopleKit). "none" paints no face at all (a bronze statue).
func set_expression(name: String) -> void:
	expression = name
	if mesh_instance != null and mesh_instance.mesh != null:
		mesh_instance.set_instance_shader_parameter("face_expr", float(EXPRESSIONS.find(name)) if name != "none" else -1.0)


## A face for `secs`, then back to rest_face (without the model's own
## processing: it works on a driver posed and held in a car).
func react(face: String, secs: float, then := "") -> void:
	set_expression(face)
	_react_id += 1
	var id := _react_id
	if not is_inside_tree():
		return
	get_tree().create_timer(secs, false).timeout.connect(func() -> void:
		if is_instance_valid(self) and _react_id == id:
			if then != "":
				react(then, secs * 2.0)
			else:
				set_expression(rest_face))


## Change clothes. Works before or after the person is in the scene: the
## mesh is rebuilt (a few milliseconds), the pose carries on.
func set_outfit(new_outfit: Dictionary) -> void:
	outfit = Outfit.complete(new_outfit)
	if mesh_instance != null:
		_put_mesh()


## Show `n` armour plates (0 takes the carrier off). Rebuilds the body
## mesh, like a change of clothes, only when the count changes.
func set_armour_plates(n: int) -> void:
	n = clampi(n, 0, 3)
	if n == armour_plates:
		return
	armour_plates = n
	if mesh_instance != null:
		_put_mesh()


## Change the whole look (skin, hair, height, build, outfit) of a person
## already in the scene: the body and skeleton are rebuilt (height changes
## the bones), the walk and pose carry on.
func set_look(appearance: Dictionary) -> void:
	set_appearance(appearance)
	outfit = Outfit.complete(outfit)
	if skeleton == null:
		return
	remove_child(skeleton)
	skeleton.free()
	skeleton = null
	mesh_instance = null
	_rest.clear()
	_build()


## A random everyday look, seeded so a pedestrian keeps theirs.
static func random_appearance(rng: RandomNumberGenerator) -> Dictionary:
	var skins := [Color(0.95, 0.8, 0.69), Color(0.87, 0.69, 0.57), Color(0.76, 0.57, 0.43), Color(0.58, 0.4, 0.28), Color(0.4, 0.27, 0.19)]
	var hairs := [Color(0.1, 0.08, 0.07), Color(0.23, 0.16, 0.11), Color(0.45, 0.3, 0.18), Color(0.72, 0.58, 0.36), Color(0.62, 0.6, 0.58)]
	return {
		"skin": skins[rng.randi() % skins.size()],
		"hair": hairs[rng.randi() % hairs.size()],
		"height": rng.randf_range(1.6, 1.88),
		"build": rng.randf_range(0.9, 1.12),
		"hair_style": rng.randi() % 3,
		"outfit": Outfit.random(rng),
	}.merged(PeopleKit.random_body(rng), true)


## Call every physics frame.
## speed: m/s over the ground. accel: m/s² along the way the person faces
## (positive when speeding up). turn: radians per second, positive to the left.
## angle: the way they're stepping, relative to the way they face (see
## move_angle).
## How far down the head is, crouching (m).
func crouch_drop() -> float:
	return CROUCH_DROP * 1.25 * _k * smoothstep(0.0, 1.0, _crouch_t)


func set_motion(speed: float, accel := 0.0, turn := 0.0, angle := 0.0) -> void:
	_target_speed = speed
	move_angle = angle
	_target_accel = accel
	_target_turn = turn
	# Lean into turns only when running: people walk round corners by
	# stepping, not by tipping over, and leaning at a walk made every small
	# heading correction rock the whole body. Set here (a physics step)
	# rather than per frame, so physics interpolation keeps it smooth.
	var run := smoothstep(2.6, 4.6, speed / _k)
	var lean := clampf(atan(turn * speed / 9.8) * 0.6 * run, -0.15, 0.15)
	rotation.z = lerpf(rotation.z, lean, 0.12)


func _process(delta: float) -> void:
	if skeleton == null:
		return
	# Posing is a few dozen bones set by hand each frame: not at all past
	# where the body is drawn, and every third frame (with the time since)
	# past FAR_POSE, where a step's detail can't be seen.
	# (In the game's own view only: the character creator's preview has its
	# own camera.)
	var cam := Car.camera_position(self) if get_viewport() == get_tree().root else Vector3.INF
	if cam != Vector3.INF:
		var d2 := cam.distance_squared_to(global_position)
		if draw_distance > 0.0 and d2 > (draw_distance + 5.0) * (draw_distance + 5.0):
			_held_dt = minf(_held_dt + delta, 0.25)
			end_climb() # nobody to see it: straight to the end
			end_cross()
			_face_yaw = INF # (back in sight, facing whichever way they do then)
			return
		if d2 > FAR_POSE * FAR_POSE:
			_held_dt += delta
			_held_frames += 1
			if _held_frames < 3:
				return
		delta += _held_dt
		_held_dt = 0.0
		_held_frames = 0
	_t += delta
	if _climb_u >= 0.0:
		_climb_step(delta)
	if _cross_u >= 0.0:
		_cross_step(delta)
		return
	if seated and _climb_u < 0.0:
		_feet_ok = false # standing up again, the feet start under them
		_seated_pose()
		if seated_lean > 0.001:
			# Leaning out of a passenger seat with the marker up.
			_aim_t = move_toward(_aim_t, maxf(aim, RELOAD_READY if reload >= 0.0 else 0.0), delta / 0.14)
			_aim_pitch = lerpf(_aim_pitch, aim_pitch if aim > 0.0 else 0.0, 1.0 - exp(-25.0 * delta))
			_reload_t = move_toward(_reload_t, 1.0 if reload >= 0.0 else 0.0, delta / 0.12)
			_step_hits(delta)
			_lean_out_pose()
			_hold_marker()
			return
		_aim_t = 0.0
		_reload_t = 0.0
		_gun_yaw = 0.0
		if _marker != null:
			_marker.visible = false
		if _pod != null:
			_pod.visible = false
		if _pump != null:
			_pump.visible = false
		_task_pose(delta, true)
		_hands_up_pose(delta)
		return
	skeleton.set_bone_pose_scale(BodyBuilder.HEAD, Vector3.ONE)
	_gun_yaw = 0.0
	_speed = lerpf(_speed, _target_speed, 1.0 - exp(-12.0 * delta))
	_accel = lerpf(_accel, clampf(_target_accel, -14.0, 14.0), 1.0 - exp(-10.0 * delta))
	_turn = lerpf(_turn, clampf(_target_turn, -6.0, 6.0), 1.0 - exp(-8.0 * delta))
	var s := maxf(0.0, _speed) / _k
	# A reload brings the marker up to a low ready if it isn't up already.
	_aim_t = move_toward(_aim_t, maxf(aim, RELOAD_READY if reload >= 0.0 else 0.0), delta / 0.14)
	_aim_pitch = lerpf(_aim_pitch, aim_pitch if aim > 0.0 else 0.0, 1.0 - exp(-25.0 * delta))
	_reload_t = move_toward(_reload_t, 1.0 if reload >= 0.0 else 0.0, delta / 0.12)

	# Stepping direction: forward, sideways or backward. Backing up runs the
	# walk in reverse with the hips toward the front; sideways, the hips turn
	# part of the way toward the step and the legs reach out the rest, while
	# the chest turns back to face ahead.
	# Not aiming, the owner faces the way it goes; but while the drawn body
	# is still coming round to that (_face_yaw), the legs step the way it's
	# really going from the drawn hips: back, doubling back; sideways, in a
	# sharp turn. (Stepped ahead of hips turned away, the legs crossed.)
	var step_angle := move_angle
	if _aim_t <= 0.0 and _face_yaw != INF and Vector2(_vel.x, _vel.z).length() > 0.3:
		step_angle = angle_difference(_face_yaw, atan2(-_vel.x, -_vel.z))
	var want_dir := Vector2(sin(step_angle), cos(step_angle)) if s > 0.15 else Vector2(0.0, 1.0)
	_move_dir = _move_dir.lerp(want_dir, 1.0 - exp(-14.0 * delta))
	var dir_angle := atan2(_move_dir.x, _move_dir.y)
	if _backward and cos(dir_angle) > 0.25:
		_backward = false
	elif not _backward and cos(dir_angle) < -0.25:
		_backward = true
	var stepping := wrapf(dir_angle - (PI if _backward else 0.0), -PI, PI) # where the legs go, hip-forward frame
	var dir_sign := -1.0 if _backward else 1.0
	var hip_yaw_goal := clampf(stepping * 0.7, -1.0, 1.0)
	_hip_yaw = lerpf(_hip_yaw, hip_yaw_goal, 1.0 - exp(-10.0 * delta))
	var reach := stepping - _hip_yaw # what the legs swing out on top of the hips' turn
	var fwd_amount := clampf(cos(dir_angle), 0.0, 1.0) # 1 straight ahead: only then lean into a run

	# Stepping comes on with speed straight away, but on a stop it carries on
	# until the foot in the air has come down beside the other.
	var want := clampf(s / 0.9, 0.0, 1.0)
	if want >= _stride:
		_stride = want
	else:
		_stride = maxf(want, _stride - delta * 3.2)
	var moving := _stride # 0 standing .. 1 walking
	var run := smoothstep(2.6, 4.4, s) # 0 walking .. 1 running
	_crouch_t = move_toward(_crouch_t, crouch, delta / 0.16)
	var cr := smoothstep(0.0, 1.0, _crouch_t)
	# Cycles per second (two steps each): about 1.8 steps/s at a stroll, 2.1
	# at a brisk walk, 2.9 running.
	var cadence := clampf(0.6 + 0.24 * s, 0.85, 1.45)
	var rate := cadence * moving
	if want < 0.05 and (_swing[0] >= 0.0 and not _shuffling[0] or _swing[1] >= 0.0 and not _shuffling[1]):
		rate = maxf(rate, cadence * 0.8) # the last step comes down
	elif want < 0.05:
		rate = 0.0
	_stopping = want < 0.05
	# A planted foot left behind (doubling back, or a sharp turn) is picked
	# up sooner: the steps come quicker and shorter till the feet are back
	# under the body, as people do. (It used to stay down its full time,
	# the leg stretched out to a metre, and then jump back under them.)
	var hurry := 1.0 + 3.5 * _stretch if rate > 0.0 else 1.0
	_phase = fmod(_phase + TAU * rate * hurry * delta, TAU)
	# How much of each cycle a foot is on the ground: walking, more than half
	# (both down for a moment each step); running, a quarter or so (both in
	# the air between). Set so a planted foot covers FOOT_SPAN of ground.
	if rate > 0.05:
		var duty := clampf(lerpf(WALK_SPAN, FOOT_SPAN, run) * _k * rate / maxf(_speed, 0.05), lerpf(0.5, 0.22, run), 0.68)
		_duty = lerpf(_duty, duty, 1.0 - exp(-8.0 * delta))
	# How far the legs reach, for the arms' swing to go with it.
	var swing := asin(clampf(s / (4.0 * LEG * cadence), 0.0, 0.72)) * lerpf(0.78, 0.72, run)
	swing = maxf(swing, 0.12 * moving)

	# Weight: starting and stopping tip the body (forward on a start, back on
	# a stop) on an underdamped spring, so a stop rocks back and settles with
	# a little overshoot; a hard stop or a burst of speed also dips the hips.
	var lean_goal := clampf(_accel * 0.022, -0.14, 0.17)
	var sl := _bouncy(_lean, _lean_vel, lean_goal, 13.0, 0.42, delta)
	_lean = sl[0]
	_lean_vel = sl[1]
	var sink_goal := clampf(absf(_accel) * 0.0022, 0.0, 0.03)
	var sk := _bouncy(_sink, _sink_vel, sink_goal, 16.0, 0.45, delta)
	_sink = sk[0]
	_sink_vel = sk[1]

	var impact := 0.0 # hips dip just after each foot lands
	for side in 2:
		var p := _phase + (PI if side == 1 else 0.0)
		var since := _foot_phase(side) / maxf(_duty, 0.01) # 0 landed .. 1 lifting
		if _swing[side] < 0.0:
			impact = maxf(impact, smoothstep(0.0, 0.15, since) * (1.0 - smoothstep(0.15, 0.6, since)) * moving)

		# Arms swing with the opposite leg; elbows bend more when running.
		# The swing is a little behind the legs (the arms are pendulums, pulled
		# along by the shoulders), more forward than back, and the arms come
		# in toward the body as they swing forward. A shade bigger than life.
		var arm_swing := lerpf(0.26, 0.8, run) * moving * clampf(swing / 0.45, 0.4, 1.2)
		var other := sin(p + PI - 0.25)
		# Arms swing forward a little on a stop and back on a start, with the lean.
		var arm_x := other * arm_swing + 0.02 * moving - run * 0.12 - _lean * 0.8
		var arm := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
		var out := 0.03 + 0.05 * run - maxf(0.0, other) * 0.04 * moving
		_rot(arm, Vector3(arm_x, 0.0, -out if side == 0 else out))
		_rot(arm + 1, Vector3(0.1 + moving * 0.08 + run * 1.35 + maxf(0.0, other) * lerpf(0.15, 0.3, run) * moving, 0.0, 0.0))
		_carry_arm(side, arm, arm_x, out)

	# Hips. The right leg is in mid-stance at phase 0 and the left at PI.
	# Bob: highest over the planted foot walking, in the air running, with a
	# small dip as each foot takes the weight. Shift: a little over the
	# planted foot. Drop: the side of the swinging leg dips a few degrees.
	# Twist: the hip of the leg going forward goes forward with it. All
	# small: they read as weight, not as sway.
	var bob_amp := lerpf(0.01, -0.04, run) * moving
	var breathe := sin(_t * 1.7) * 0.006 * (1.0 - moving)
	var idle_shift := sin(_t * 0.45) * 0.008 * (1.0 - moving)
	var c := cos(_phase)
	var sideways := 0.012 * c * moving * (1.0 - run * 0.6)
	var hip_drop := 0.035 * c * moving * (1.0 - run * 0.4)
	var hip_twist := -0.08 * sin(_phase) * moving * (1.0 + run * 0.5)
	var height := -0.06 * run + bob_amp * cos(2.0 * _phase) * (1.0 - 0.5 * cr) - impact * lerpf(0.004, 0.02, run) - _sink - CROUCH_DROP * _k * cr
	skeleton.set_bone_pose_position(BodyBuilder.HIPS, _rest[BodyBuilder.HIPS] + Vector3(idle_shift + sideways, height, 0.0))
	# Turning, the shoulders lead and the hips follow over the planted feet,
	# so the legs don't wring round under a body that's already turned.
	_plant_lag = lerpf(_plant_lag, _plant_lag_goal, 1.0 - exp(-14.0 * delta))
	var low_yaw := _hip_yaw + _plant_lag
	_face_step(delta, run)
	_rot(BodyBuilder.HIPS, Vector3(-_lean * 0.25, hip_twist + low_yaw - _face_lag, hip_drop))
	# The spine takes the hip drop back out so the shoulders stay level, and
	# turns the shoulders the other way from the hips, with the arms.
	# Aiming, the shoulders stay square (a steady aim) and the chest tips
	# back a little to aim up, forward to aim down.
	var lean := 0.035 * moving + 0.24 * run * lerpf(0.25, 1.0, fwd_amount) + _lean * 0.75 + CROUCH_LEAN * cr * (1.0 - 0.6 * _aim_t)
	var twist := 0.13 * sin(_phase - 0.2) * moving * (1.0 + run * 0.6) * (1.0 - 0.75 * _aim_t)
	var aim_tilt := _aim_pitch * 0.3 * _aim_t
	_step_hits(delta)
	var fl := _flinch
	# Older bodies stoop a little at the shoulders, the head up to look ahead.
	var stoop := 0.12 if str(face_extras.get("body", "")).begins_with("older") else 0.0
	lean += stoop
	_rot(BodyBuilder.SPINE, Vector3(-lean * 0.5 + breathe + aim_tilt * 0.5 + fl.x * 0.5, -hip_twist * 0.5 + twist * 0.5 - low_yaw * 0.6, -hip_drop * 0.75 + fl.y * 0.5))
	_rot(BodyBuilder.CHEST, Vector3(-lean * 0.5 + aim_tilt * 0.5 + fl.x * 0.5, -hip_twist * 0.5 + twist * 0.5 - low_yaw * 0.4, -hip_drop * 0.25 + fl.y * 0.5))
	skeleton.set_bone_pose_scale(BodyBuilder.CHEST, Vector3(1.0 + breathe, 1.0 + breathe, 1.0 + breathe * 2.0))
	# Keep the head steady, level and looking ahead (it lags the lean a
	# little); aiming, it looks up or down along the aim.
	var look := (_aim_pitch * 0.7 - aim_tilt) * _aim_t
	# Turning, the head looks round first (the body comes after it).
	var lead := clampf(_face_lag, -0.9, 0.9) * 0.35
	_rot(BodyBuilder.NECK, Vector3(lean * 0.4 + look * 0.4, -twist * 0.5 + lead, 0.0))
	_rot(BodyBuilder.HEAD, Vector3(lean * 0.3 - _lean_vel * 0.004 + look * 0.6 + _flinch_head * 0.35, -twist * 0.5 + lead, 0.0))
	_legs(delta, rate, moving, run, cr)

	_hold_marker()
	if _climb_u >= 0.0:
		_climb_blend()
	_task_pose(delta, false)
	_hands_up_pose(delta)
	if tuck > 0.001:
		_tuck_pose(smoothstep(0.0, 1.0, tuck))


## Ground a planted foot covers (m, 1.75 m person): the ankle's travel
## under the body plus the roll from heel to toe.
const FOOT_SPAN := 0.85
## Walking, a shorter stretch on each foot: the feet land nearer under the
## body, so the legs reach them nearly straight (Joe: a longer one was "a
## big strut", knees bent and hips down).
const WALK_SPAN := 0.66
## The foot's heel and ball, from the ankle (1.75 m person, foot's space).
const HEEL := Vector3(0.0, -0.085, 0.05)
const BALL := Vector3(0.0, -0.085, -0.115)
const ANKLE_UP := 0.085
## How far a planted foot can point from the way the body faces, walking,
## before it pivots round on the ball (radians). Wider, a sharp turn wrung the legs
## round under the hips (Joe: "a jello man").
const PIVOT := 0.45


## How fast the drawn body can turn (rad/s): walking, a half turn in about
## a third of a second; running, a little quicker. The player's body swings
## round to the stick in a few hundredths of a second, and drawn that fast
## the legs were wrung round on planted feet and the swinging foot thrown
## about (Joe: the stick waggled, he "still looks like jelly").
const TURN_RATE := 9.0
const TURN_RATE_RUN := 11.0


## The drawn body's facing, after the owner's at a person's pace. Aiming,
## seated, climbing or tucked (a roll), it's the owner's own, straight away.
func _face_step(delta: float, run: float) -> void:
	var body := _drawn_xform()
	var fwd := -body.basis.z
	var yaw := atan2(-fwd.x, -fwd.z)
	var free := _climb_u < 0.0 and _cross_u < 0.0 and not seated and tuck < 0.001 and _feet_ok
	# (Put somewhere new, it faces the new way straight off.)
	var moved := _last_pos != Vector3.INF and Vector3(body.origin.x, 0.0, body.origin.z).distance_to(_last_pos) > 1.0 * _k
	if _face_yaw == INF or not free or moved:
		_face_yaw = yaw
	elif _aim_t > 0.0:
		# Aiming: onto the target quick (the marker goes where it points).
		_face_yaw = lerp_angle(_face_yaw, yaw, 1.0 - exp(-40.0 * delta))
	else:
		var off := angle_difference(_face_yaw, yaw)
		# A spring at the top of its speed: small corrections go straight
		# through; a big swing turns at TURN_RATE and eases in at the end.
		var step := clampf(off * (1.0 - exp(-22.0 * delta)), -1.0, 1.0)
		var most := lerpf(TURN_RATE, TURN_RATE_RUN, run) * delta
		# (Slower while it's come round past a foot that's down: it can't
		# turn further on it till that foot steps round.)
		most *= lerpf(1.0, 0.1, smoothstep(0.02 * _k, 0.1 * _k, _crossed))
		_face_yaw = wrapf(_face_yaw + clampf(step, -most, most), -PI, PI)
	_face_lag = angle_difference(_face_yaw, yaw)


## Where foot `side` is in its cycle: 0 as it lands, _duty as it lifts, 1
## as it lands again. The left foot is mid-stance at phase PI, the right
## at 0.
func _foot_phase(side: int) -> float:
	var p := _phase + (PI if side == 1 else 0.0)
	return fposmod((p - PI + _duty * PI) / TAU, 1.0)


## The ankle (world x, z; height above the ground in y) of a foot planted
## flat at `at`, pointing `yaw`, rolled `pitch` (toes up +): back on the
## heel, or up on the ball.
func _rolled(at: Vector3, yaw: float, pitch: float) -> Vector3:
	var pivot := (HEEL if pitch > 0.0 else BALL) * _k
	var ankle := pivot + Basis(Vector3.RIGHT, pitch) * (-pivot)
	var off := Basis(Vector3.UP, yaw) * Vector3(ankle.x, 0.0, ankle.z)
	return Vector3(at.x + off.x, ankle.y + ANKLE_UP * _k, at.z + off.z)


## Where the body is drawn this frame (between physics steps when they're
## interpolated, as it's drawn).
func _drawn_xform() -> Transform3D:
	if is_inside_tree() and is_physics_interpolated_and_enabled():
		return get_global_transform_interpolated()
	return global_transform if is_inside_tree() else transform


## The legs: each foot planted where it landed until it lifts, then
## stepped to where the body will be over it halfway through its next time
## down, rolling heel to toe; the legs reach them (two-bone IK), and the
## hips come down if a leg can't.
func _legs(delta: float, rate: float, moving: float, run: float, cr: float) -> void:
	var body := _drawn_xform()
	var pos := body.origin
	var fwd := -body.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	# (The way the drawn body faces, behind the owner's in a quick turn.)
	fwd = fwd.rotated(Vector3.UP, -_face_lag)
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	# Across the hips, which turn part way toward a step to the side: the
	# feet go either side of them. (Beside the chest instead, stepping
	# sideways in a turn, they crossed under the hips.)
	var hip_right := right.rotated(Vector3.UP, _hip_yaw + _plant_lag)
	var yaw := atan2(-fwd.x, -fwd.z)
	var flat := Vector3(pos.x, 0.0, pos.z)
	var jumped := _last_pos == Vector3.INF or flat.distance_to(_last_pos) > 1.0 * _k
	if not jumped and delta > 0.0:
		var v := (flat - _last_pos) / delta
		_vel = _vel.lerp(v, 1.0 - exp(-20.0 * delta))
	_last_pos = flat
	if _last_yaw != INF and not jumped and delta > 0.0:
		var spin := clampf(angle_difference(_last_yaw, yaw) / delta, -8.0, 8.0)
		_spin = lerpf(_spin, spin, 1.0 - exp(-12.0 * delta))
		_spin_now = lerpf(_spin_now, spin, 1.0 - exp(-40.0 * delta))
	else:
		_spin = 0.0
		_spin_now = 0.0
	_last_yaw = yaw
	# Feet a little apart standing; closer to one line walking and running.
	var width := lerpf(0.11, lerpf(0.085, 0.07, run), moving) * _k + 0.03 * _k * cr
	# Getting out, the legs swing out over the sill onto the ground by the
	# door: the feet go where they stand.
	if _climb_u >= 0.0 and _climb_dir < 0.0:
		_feet_ok = false
	if jumped or not _feet_ok:
		_vel = Vector3.ZERO
		for side in 2:
			var sgn := -1.0 if side == 0 else 1.0
			_foot_at[side] = flat + right * width * sgn
			_foot_yaw[side] = yaw
			_swing[side] = -1.0
			_shuffling[side] = false
			_last_phi[side] = _foot_phase(side)
		_feet_ok = true
	var speed := Vector2(_vel.x, _vel.z).length()
	var ahead := clampf(_vel.dot(fwd) / maxf(speed, 0.3), -1.0, 1.0) # +1 forward, -1 backing up
	# Heel strike and push-off: toes up as the heel lands, then up on the
	# ball to push off; backing up, the other way round and less of it.
	var strike := lerpf(0.28, 0.12, run) * maxf(ahead, 0.0) * moving - 0.15 * maxf(-ahead, 0.0) * moving
	var push := lerpf(0.55, 0.75, run) * maxf(ahead, 0.0) * moving + 0.1 * maxf(-ahead, 0.0) * moving
	var lift := lerpf(0.055, 0.4, run) * _k * (1.0 - 0.3 * cr)
	var ankles := _leg_ankles
	var pitches := _leg_pitches
	var yaws := _leg_yaws
	var walking := rate > 0.0
	for side in 2:
		var sgn := -1.0 if side == 0 else 1.0
		var phi := _foot_phase(side)
		var wrapped := walking and phi < _last_phi[side] - 0.5
		_last_phi[side] = phi
		# A foot left far behind (the body was moved): put it back under them.
		if flat.distance_to(Vector3(_foot_at[side].x, 0.0, _foot_at[side].z)) > 1.3 * _k and _swing[side] < 0.0:
			_foot_at[side] = flat + right * width * sgn
			_foot_yaw[side] = yaw
		var land_yaw := yaw + sgn * 0.08
		if _swing[side] < 0.0:
			# Planted. Lifts when its time's up.
			# (Not while the other's taking a quick step: that'd be a hop.)
			var other_quick := _swing[1 - side] >= 0.0 and _shuffling[1 - side]
			# How far the body's turned past it: on the other foot's side.
			var wrong := -(Vector3(_foot_at[side].x, 0.0, _foot_at[side].z) - flat).dot(hip_right) * sgn
			if walking and phi >= _duty and not _stopping and not other_quick:
				_swing[side] = 0.0
				_shuffling[side] = false
				# (From where it is in the cycle: held down late, the step's
				# quicker, not jumped part way through.)
				_lift_duty[side] = clampf(phi, _duty, 0.9)
			elif walking and not _stopping and _swing[1 - side] < 0.0 and (wrong > 0.06 * _k or flat.distance_to(Vector3(_foot_at[side].x, 0.0, _foot_at[side].z)) > lerpf(0.6, 0.75, run) * _k):
				# Turning round, the body's come round past this foot and
				# it'd be left under the other leg (or it's gone off and
				# left it well behind): a quick step out to its own side,
				# there and then, as people pivot.
				_swing[side] = 0.0
				_shuffling[side] = true
			elif not walking and _swing[1 - side] < 0.0:
				# Standing: shuffle a foot back under them if the body's
				# turned or moved off it (one foot at a time).
				var home := flat + right * width * sgn
				var off := Vector3(_foot_at[side].x, 0.0, _foot_at[side].z).distance_to(home)
				var climb := _climb_u >= 0.0
				if off > (0.08 if climb else 0.16) * _k or absf(angle_difference(_foot_yaw[side], yaw)) > (0.35 if climb else 0.6):
					_swing[side] = 0.0
					_shuffling[side] = true
			if _swing[side] >= 0.0:
				var was := clampf(phi / maxf(_duty, 0.01), 0.0, 1.0) if not _shuffling[side] else 0.0
				_lift_pitch[side] = -push * smoothstep(0.5, 1.0, was) if not _shuffling[side] else 0.0
				_lift_at[side] = _rolled(_foot_at[side], _foot_yaw[side], _lift_pitch[side])
				_lift_yaw[side] = _foot_yaw[side]
				_lift_body[side] = flat
				_swing_w[side] = _lift_at[side]
				_swing_r[side] = _lift_at[side] - flat
				_swing_yaw[side] = _foot_yaw[side]
				_swing_e[side] = 0.0
		if _swing[side] >= 0.0:
			var land: Vector3
			var u: float
			var up := lift
			if _shuffling[side]:
				var quick := walking and _climb_u < 0.0 # a quick step turning round
				# (A quick step hurries too, if the foot that's down is being
				# left behind: it can't lift till this one's down.)
				var quick_rate := 1.0 + (2.0 * _stretch if quick else 0.0)
				_swing[side] = minf(1.0, _swing[side] + delta * quick_rate / (0.22 if _climb_u >= 0.0 or quick else 0.3))
				u = _swing[side]
				land = flat + right * width * sgn
				up = 0.05 * _k
				if quick:
					land = flat + hip_right * width * sgn * 1.5 + _vel * (1.0 - u) * 0.22
					up = lift
			else:
				var d := _lift_duty[side]
				u = 1.0 if wrapped else clampf((phi - d) / maxf(1.0 - d, 0.01), 0.0, 1.0)
				_swing[side] = u
				# Down where the body will be over it halfway through its time
				# on the ground.
				var r := maxf(rate, 0.3)
				# (Running, a little less far ahead: the foot comes down nearer
				# under the body and the stride is in the air.)
				var mid := _duty * lerpf(0.5, 0.4, run) / r
				var t := (1.0 - phi) / r + mid
				if wrapped:
					t = mid
				# On a curve, round it: the body's heading turns as it goes,
				# so the step lands on the arc (the chord is turned half as
				# far), and the foot points the way the body will face over
				# it rather than the way it faces now.
				var ahead_t := minf(t, 0.7)
				# (Only while it's still turning: a quick turn that's done
				# mustn't put the foot down past it.)
				var turning := minf(absf(_spin), absf(_spin_now)) * signf(_spin) if _spin * _spin_now > 0.0 else 0.0
				var bend := clampf(turning * ahead_t, -0.5, 0.5)
				var go := _vel.rotated(Vector3.UP, bend * 0.5) * ahead_t
				go = go.limit_length(0.95 * _k)
				var side_dir := (hip_right * sgn).rotated(Vector3.UP, bend)
				land = flat + go + side_dir * width
				land_yaw += bend
				# Never on the far side of the other foot, if it's down: out
				# to its own side by a little at least (Joe: turning round,
				# "the legs still cross over funny").
				var other := 1 - side
				if _swing[other] < 0.0:
					var gap := (land - _foot_at[other]).dot(side_dir)
					var need := 0.12 * _k
					if gap < need:
						land += side_dir * minf(need - gap, 0.4 * _k)
			# (Down on its own side of the body, as it goes round in the air
			# below: or it'd land nudged and jump back.)
			var own_land := (land - flat).dot(hip_right) * sgn
			if own_land < 0.05 * _k:
				land += hip_right * sgn * (0.05 * _k - own_land)
			var land_pitch := strike if not _shuffling[side] else 0.0
			var to := _rolled(land, land_yaw, land_pitch)
			var e := smoothstep(0.0, 1.0, u)
			# Each frame the foot goes its share of what's left of the way
			# to where it'll land: where it lands can move (the stick thrown
			# round) and the foot bends its path, never jumps.
			var e0 := _swing_e[side]
			var f := 1.0 if e0 >= 0.999 else clampf((e - e0) / (1.0 - e0), 0.0, 1.0)
			_swing_e[side] = e
			_swing_w[side] = _swing_w[side].lerp(to, f)
			_swing_r[side] = _swing_r[side].lerp(to - flat, f)
			var at := _swing_w[side]
			if run > 0.0:
				# Running, the foot comes away with the body as it leaves the
				# ground (in the world it'd be left a metre behind before it
				# got going).
				var rel := _swing_r[side] + flat
				at = at.lerp(Vector3(rel.x, at.y, rel.z), run)
			# Up and over: running, the heel kicks up behind first and the
			# foot comes through after it.
			var arc := sin(PI * pow(u, lerpf(1.0, 0.6, run)))
			at.y += up * arc
			# A foot that lifted on the wrong side of the body (it came
			# round past it) goes round on its own side, not through the
			# other leg: seen from behind, the legs crossed in an X.
			var own := (at - flat).dot(hip_right) * sgn
			var keep := 0.05 * _k
			if own < keep:
				at += hip_right * sgn * (keep - own) * smoothstep(0.03, 0.2, u)
			ankles[side] = at
			_swing_yaw[side] = lerp_angle(_swing_yaw[side], land_yaw, f)
			yaws[side] = _swing_yaw[side]
			# In the air it turns with the leg: never left pointing the way
			# the body faced before a quick turn.
			var off := angle_difference(yaw + _square, yaws[side])
			if absf(off) > PIVOT:
				yaws[side] = yaw + _square + signf(off) * PIVOT
			pitches[side] = lerpf(_lift_pitch[side], land_pitch, smoothstep(0.15, 0.95, u)) - 0.12 * arc * (1.0 - run) * moving
			if u >= 1.0:
				_swing[side] = -1.0
				stepped.emit(side, land, run, _shuffling[side])
				_shuffling[side] = false
				_foot_at[side] = land
				# (The way it came down pointing, inside PIVOT: set down past
				# it, it'd be swung round on its ball the next frame, the heel
				# jumping.)
				_foot_yaw[side] = yaws[side]
		else:
			# Planted: heel down, flat, then up on the ball as it pushes off.
			var su := clampf(phi / maxf(_duty, 0.01), 0.0, 1.0)
			var pitch := strike * (1.0 - smoothstep(0.0, 0.22, su)) - push * smoothstep(0.5, 1.0, su)
			# The body turning on a planted foot: it pivots on the ball
			# (with the hips held back toward it, the leg twists only
			# about half this).
			# (Standing, wider: past 0.6 a foot shuffles round instead.)
			# (Against the hips, where they've turned to keep the feet apart.)
			var turned := angle_difference(yaw + _square, _foot_yaw[side])
			var pivot := PIVOT if walking else 0.7
			if absf(turned) > pivot:
				# Round the ball of the foot, not the ankle: the ball stays
				# where it is and the heel swings.
				var ball := Vector3(BALL.x, 0.0, BALL.z) * _k
				var new_yaw := yaw + _square + signf(turned) * pivot
				var at_ball := _foot_at[side] + Basis(Vector3.UP, _foot_yaw[side]) * ball
				_foot_at[side] = at_ball - Basis(Vector3.UP, new_yaw) * ball
				_foot_yaw[side] = new_yaw
			ankles[side] = _rolled(_foot_at[side], _foot_yaw[side], pitch)
			pitches[side] = pitch
			yaws[side] = _foot_yaw[side]

	# A planted foot the body's gone off (past about where a walking step
	# lifts): the step hurries (_process).
	var far := 0.0
	var crossed := 0.0
	for side in 2:
		if _swing[side] < 0.0:
			var rel := Vector3(_foot_at[side].x, 0.0, _foot_at[side].z) - flat
			far = maxf(far, smoothstep(lerpf(0.42, 0.55, run) * _k, lerpf(0.65, 0.8, run) * _k, rel.length()))
			# (Or the body's turned till it's on the wrong side of them:
			# crossed under.)
			var wrong := -rel.dot(hip_right) * (-1.0 if side == 0 else 1.0)
			far = maxf(far, smoothstep(0.02 * _k, 0.2 * _k, wrong))
			crossed = maxf(crossed, wrong)
	_stretch = far if walking else 0.0
	_crossed = crossed if walking else 0.0

	# The hips follow the planted feet round part of the way (the shoulders
	# lead a turn, the hips come after, the feet last).
	var lag := 0.0
	var planted := 0
	for side in 2:
		if _swing[side] < 0.0:
			lag += angle_difference(yaw, _foot_yaw[side] - (-0.08 if side == 0 else 0.08))
			planted += 1
	_plant_lag_goal = clampf(lag / planted * 0.5, -0.4, 0.4) if planted > 0 and _climb_u < 0.0 else 0.0

	# Into the skeleton's space, from the ground under the body.
	var skel := body * skeleton.transform
	var inv := skel.affine_inverse()
	var ground := pos.y
	var targets := _leg_targets
	var bases := _leg_bases
	var inv_b := inv.basis.orthonormalized()
	for side in 2:
		var a := ankles[side]
		targets[side] = inv * Vector3(a.x, ground + a.y, a.z)
		bases[side] = inv_b * Basis.from_euler(Vector3(pitches[side], yaws[side], 0.0))
	# The hips come down as far as the legs need to reach (straight away),
	# and back up gently.
	# (The hips are the root bone: their pose is where they are.)
	var hips := Transform3D(Basis(skeleton.get_bone_pose_rotation(BodyBuilder.HIPS)), skeleton.get_bone_pose_position(BodyBuilder.HIPS))
	# The hips turn as far as it takes (up to a point) to keep the left
	# foot on their left and the right on their right, and the waist turns
	# the chest back: the pelvis goes with the legs. However the feet came
	# to be where they are in a turn, the legs never cross in an X under
	# the hips (Joe, turning round: "the legs still cross over funny").
	var square := 0.0
	if _climb_u < 0.0:
		var across := targets[1] - targets[0]
		across.y = 0.0
		var hr := hips.basis.x
		hr.y = 0.0
		var apart := 0.06 * _k
		if across.length() > apart * 1.2 and hr.length_squared() > 0.0001:
			var psi := hr.signed_angle_to(across, Vector3.UP)
			var lim := acos(clampf(apart / across.length(), 0.0, 1.0))
			if absf(psi) > lim:
				square = clampf(psi - signf(psi) * lim, -0.5, 0.5)
	_square = lerpf(_square, square, 1.0 - exp(-30.0 * delta))
	if absf(_square) > 0.0001:
		hips.basis = Basis(Vector3.UP, _square) * hips.basis
		skeleton.set_bone_pose_rotation(BodyBuilder.HIPS, hips.basis.get_rotation_quaternion())
		skeleton.set_bone_pose_rotation(BodyBuilder.SPINE, Quaternion(Vector3.UP, -_square * 0.6) * skeleton.get_bone_pose_rotation(BodyBuilder.SPINE))
		skeleton.set_bone_pose_rotation(BodyBuilder.CHEST, Quaternion(Vector3.UP, -_square * 0.4) * skeleton.get_bone_pose_rotation(BodyBuilder.CHEST))
	var reach := (_rest[BodyBuilder.LOWER_LEG_L].length() + _rest[BodyBuilder.FOOT_L].length()) * 0.998
	var need := 0.0
	for side in 2:
		var leg := BodyBuilder.UPPER_LEG_L if side == 0 else BodyBuilder.UPPER_LEG_R
		var hip := hips * _rest[leg]
		var to := targets[side] - hip
		var across := Vector2(to.x, to.z).length()
		if across < reach and to.length() > reach:
			need = maxf(need, -to.y - sqrt(reach * reach - across * across))
	need = minf(need, 0.14 * _k)
	_hip_fix = need if need > _hip_fix else lerpf(_hip_fix, need, 1.0 - exp(-12.0 * delta))
	if _hip_fix > 0.0001:
		hips.origin.y -= _hip_fix
		skeleton.set_bone_pose_position(BodyBuilder.HIPS, hips.origin)
	for side in 2:
		var leg := BodyBuilder.UPPER_LEG_L if side == 0 else BodyBuilder.UPPER_LEG_R
		var hip := hips * _rest[leg]
		var l1 := _rest[leg + 1].length()
		var l2 := _rest[leg + 2].length()
		var sgn := -1.0 if side == 0 else 1.0
		# Knees forward over the toes, a touch out.
		var toes := bases[side] * Vector3.FORWARD
		var pole := Vector3(toes.x, 0.0, toes.z).normalized() + Vector3(sgn * 0.12, 0.15, 0.0)
		var ik := _two_bone(hip, targets[side], l1, l2, pole)
		var knee: Vector3 = ik[0]
		var foot: Vector3 = ik[1]
		var g_up := _aim_facing(_rest[leg + 1], knee - hip, ik[2])
		var g_low := _aim_facing(_rest[leg + 2], foot - knee, ik[2])
		skeleton.set_bone_pose_rotation(leg, (hips.basis.inverse() * g_up).get_rotation_quaternion())
		skeleton.set_bone_pose_rotation(leg + 1, (g_up.inverse() * g_low).get_rotation_quaternion())
		skeleton.set_bone_pose_rotation(leg + 2, (g_low.inverse() * bases[side]).get_rotation_quaternion())


## Out: both hands up, a little out to the sides, elbows a touch bent.
func _hands_up_pose(delta: float) -> void:
	_hands_t = move_toward(_hands_t, hands_up, delta / 0.3)
	if _hands_t > 0.001:
		var e := smoothstep(0.0, 1.0, _hands_t)
		for side in 2:
			var arm := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
			var up_q := Quaternion.from_euler(Vector3(2.75, 0.0, -0.35 if side == 0 else 0.35))
			skeleton.set_bone_pose_rotation(arm, skeleton.get_bone_pose_rotation(arm).slerp(up_q, e))
			skeleton.set_bone_pose_rotation(arm + 1, skeleton.get_bone_pose_rotation(arm + 1).slerp(Quaternion.from_euler(Vector3(0.35, 0.0, 0.0)), e))
			skeleton.set_bone_pose_rotation(arm + 2, skeleton.get_bone_pose_rotation(arm + 2).slerp(Quaternion.IDENTITY, e))


## The arm holding what they carry (PeopleKit.CARRY, the look's "carry"):
## a coffee or a phone held up in front in the right hand, a grocery bag
## hanging from the left with less swing, the left hand on the hockey
## bag's strap at the shoulder, both hands on a stroller's handle.
func _carry_arm(side: int, arm: int, arm_x: float, out: float) -> void:
	match str(face_extras.get("carry", "")):
		"coffee", "phone":
			if side == 1:
				_rot(arm, Vector3(0.12 + arm_x * 0.2, 0.0, out))
				_rot(arm + 1, Vector3(1.45 if str(face_extras["carry"]) == "coffee" else 1.25, 0.0, 0.0))
		"bag":
			if side == 0:
				_rot(arm, Vector3(arm_x * 0.35, 0.0, -out - 0.08))
				_rot(arm + 1, Vector3(0.05, 0.0, 0.0))
		"hockey":
			if side == 0:
				_rot(arm, Vector3(0.3, 0.0, -0.12))
				_rot(arm + 1, Vector3(2.1, 0.0, 0.0))
		"stroller":
			_rot(arm, Vector3(0.55, 0.0, -0.02 if side == 0 else 0.02))
			_rot(arm + 1, Vector3(0.5, 0.0, 0.0))


## Arms: blend from the walk's swing (or the seated pose) into holding a
## marker up to the right shoulder, aimed along the view. It comes up from
## low in the hands as the aim comes on.
func _hold_marker() -> void:
	var spec := MarkerModel.spec(weapon_id)
	var gun := _marker_xform(_aim_pitch, _aim_t)
	if _reload_t > 0.001:
		# Reloading: the marker dips and rolls toward you, hopper up, so the
		# left hand can get to it.
		var e := smoothstep(0.0, 1.0, _reload_t)
		var dir := -gun.basis.z
		gun.basis = Basis(dir, -0.45 * e) * Basis(gun.basis.x, -0.22 * e) * gun.basis
	if _recoil_roll != 0.0:
		gun.basis = Basis(-gun.basis.z, _recoil_roll * _recoil) * gun.basis
	if _aim_t > 0.001 and _marker == null:
		_marker = MeshInstance3D.new()
		_marker.name = "Marker"
		_marker.mesh = MarkerModel.mesh_for(weapon_id)
		skeleton.add_child(_marker)
	if _marker != null:
		var want := MarkerModel.mesh_for(weapon_id)
		if _marker.mesh != want:
			_marker.mesh = want
		_marker.visible = _aim_t > 0.001
		_marker.transform = gun
	if bool(spec.get("throw", false)):
		if _pump != null:
			_pump.visible = false
		_throw_pose(gun)
		return
	# The Farmhand's fore-end, where the pump has it.
	var pump := 0.0
	if bool(spec.get("pump", false)) and _aim_t > 0.001:
		pump = _pump_offset()
		if _pump == null:
			_pump = MeshInstance3D.new()
			_pump.name = "Pump"
			_pump.mesh = MarkerModel.pump_mesh()
			skeleton.add_child(_pump)
		_pump.visible = true
		_pump.transform = gun * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, pump))
	elif _pump != null:
		_pump.visible = false
	for side in 2:
		var arm := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
		if _aim_t <= 0.001:
			skeleton.set_bone_pose_rotation(arm + 2, Quaternion.IDENTITY)
			continue
		# The hands get to the marker early in the raise and stay on it.
		var w := minf(1.0, _aim_t * 4.0)
		var q: Array = _aim_arm(side, gun, pump)
		for b in 2:
			var walk_q := skeleton.get_bone_pose_rotation(arm + b)
			skeleton.set_bone_pose_rotation(arm + b, walk_q.slerp(q[b], w))
		skeleton.set_bone_pose_rotation(arm + 2, Quaternion.IDENTITY.slerp(q[2], w))

	_reload_pose(gun)


## How far back the Farmhand's pump is (m along the marker's +Z): a beat
## after the shot the left hand racks it back, and pushes it home.
func _pump_offset() -> float:
	if _pump_t < 0.0:
		return 0.0
	var t := _pump_t - 0.1
	if t < 0.0:
		return 0.0
	if t < 0.11:
		return MarkerModel.PUMP_TRAVEL * smoothstep(0.0, 0.11, t)
	if t < 0.16:
		return MarkerModel.PUMP_TRAVEL
	if t < 0.28:
		return MarkerModel.PUMP_TRAVEL * (1.0 - smoothstep(0.16, 0.28, t))
	return 0.0


## A throwable in the right hand (the jars): held up in front at the
## ready; held back, the arm cocked behind the shoulder, the chest turned
## with it and the left arm out toward where it's going; let go, the arm
## comes over the top and follows through across the body, and the next
## one's taken up (unless that was the last).
func _throw_pose(gun: Transform3D) -> void:
	if _aim_t <= 0.001:
		return
	var dir := -gun.basis.z
	var up := gun.basis.y
	var right := gun.basis.x
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var mid := chest * ((_rest[BodyBuilder.UPPER_ARM_L] + _rest[BodyBuilder.UPPER_ARM_R]) * 0.5)
	var w := smoothstep(0.0, 1.0, _wind_t)
	# Where the jar is at the ready, wound up, over the top and followed
	# through (the chest's space, a 1.75 m person).
	var ready := mid + (right * 0.2 - up * 0.08 + dir * 0.3) * _k
	var back := mid + (right * 0.27 + up * 0.2 - dir * 0.22) * _k
	var over := mid + (right * 0.2 + up * 0.3 + dir * 0.2) * _k
	var through := mid + (right * -0.08 - up * 0.2 + dir * 0.5) * _k
	var at := ready.lerp(back, w)
	var twist := -0.38 * w # the chest turned away, to the right
	var left_out := w
	var showing := not hand_empty
	if _throw_u >= 0.0:
		var u := _throw_u
		if u < 0.22:
			var k := smoothstep(0.0, 0.22, u)
			at = back.lerp(over, k)
			twist = lerpf(-0.38, 0.05, k)
		elif u < 0.42:
			var k := smoothstep(0.22, 0.42, u)
			at = over.lerp(through, k)
			twist = lerpf(0.05, 0.32, k)
		else:
			var k := smoothstep(0.42, 1.0, u)
			at = through.lerp(ready, k)
			twist = lerpf(0.32, 0.0, k)
		left_out = 1.0 - smoothstep(0.1, 0.5, u)
		# Gone from the hand at the top; the next comes up out of the
		# pocket on the way back.
		showing = u > 0.75 and not hand_empty
	var e := minf(1.0, _aim_t * 3.0)
	if absf(twist) > 0.001:
		for b: int in [BodyBuilder.SPINE, BodyBuilder.CHEST]:
			var q := skeleton.get_bone_pose_rotation(b)
			skeleton.set_bone_pose_rotation(b, q * Quaternion(Vector3.UP, twist * 0.5 * e))
		chest = skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	if _marker != null:
		_marker.visible = showing
		# Upright in the palm, tipped forward a little as it comes over.
		var tilt := Basis(right, -0.35 * w) if _throw_u < 0.0 else Basis(right, -0.6)
		_marker.transform = Transform3D(tilt * Basis(right, up, -dir), at)
	# The right hand under the jar, fingers round it; the left out in front
	# pointing the way, or in by the chest at the ready.
	var fingers := (dir * 0.5 + up * 0.5 - right * 0.3).normalized()
	_hand_blend(1, at - right * 0.03 * _k - up * 0.02 * _k, fingers, right * 0.7 - up * 1.0 - dir * 0.2, e)
	var lh_ready := mid + (right * 0.02 - up * 0.12 + dir * 0.28) * _k
	var lh_out := mid + (-right * 0.12 + up * 0.02 + dir * 0.55) * _k
	var lh := lh_ready.lerp(lh_out, smoothstep(0.0, 1.0, left_out))
	_hand_blend(0, lh, (dir * 0.8 - right * 0.2).normalized(), -right * 0.5 - up * 1.0, e)


## The ball for a roll: the back curled, the head down, the knees up to
## the chest and the arms wrapped round the shins, blended in by `e`.
func _tuck_pose(e: float) -> void:
	var to := {
		BodyBuilder.SPINE: Vector3(-0.7, 0.0, 0.0), BodyBuilder.CHEST: Vector3(-0.55, 0.0, 0.0),
		BodyBuilder.NECK: Vector3(-0.45, 0.0, 0.0), BodyBuilder.HEAD: Vector3(-0.3, 0.0, 0.0),
	}
	for side in 2:
		var leg := BodyBuilder.UPPER_LEG_L if side == 0 else BodyBuilder.UPPER_LEG_R
		var arm := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
		var s := -1.0 if side == 0 else 1.0
		to[leg] = Vector3(2.15, 0.0, 0.12 * s)
		to[leg + 1] = Vector3(-2.35, 0.0, 0.0)
		to[leg + 2] = Vector3(0.45, 0.0, 0.0)
		to[arm] = Vector3(1.1, 0.0, -0.25 * s)
		to[arm + 1] = Vector3(1.35, 0.0, 0.0)
	for b: int in to:
		var q := Quaternion.from_euler(to[b])
		skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b).slerp(q, e))


## A shot: the marker jolts back into the shoulder and the muzzle climbs,
## and settles in about a tenth of a second (the arms follow it).
func recoil(amount := 1.0) -> void:
	var spec := MarkerModel.spec(weapon_id)
	if bool(spec.get("throw", false)):
		throw_now()
		return
	var hard := float(spec.get("recoil", 1.0)) * amount
	# An impulse on the spring: it peaks a few hundredths of a second on
	# and settles with a little overshoot. The heavy ones rock the chest
	# back too (the flinch's spring).
	_recoil_vel += hard * 52.0
	_recoil_roll = randf_range(-0.12, 0.12) * clampf(1.2 - hard, 0.2, 1.0)
	if hard > 1.2:
		_flinch_vel.x += (hard - 1.0) * 2.2
	if bool(spec.get("pump", false)):
		_pump_t = 0.0


## A throwable let go (the jars): the arm comes over and follows through.
func throw_now() -> void:
	_throw_u = 0.0
	_wind_t = 1.0


## Hit by a ball going `dir` (world): the chest is knocked the way the
## ball went and rocks back, quick and small, so a hit reads on the body
## from across a lot. `head`: the head snaps back as well.
func flinch(dir: Vector3, amount := 1.0, head := false) -> void:
	var local := global_basis.inverse() * dir
	# Forward is -Z: a ball going +Z (hit from the front) tips the chest
	# back (+x in the spine's pitch); one going sideways rolls it.
	_flinch_vel += Vector2(local.z * 7.0, -local.x * 6.0) * amount
	if head:
		_flinch_head = 1.0


## An underdamped spring step (frequency in rad/s, damping ratio below 1
## overshoots). Returns [value, velocity].
static func _bouncy(x: float, v: float, goal: float, freq: float, damping: float, delta: float) -> Array:
	# Semi-implicit Euler in small steps, so it's stable at any frame rate.
	var steps := maxi(1, ceili(delta / 0.008))
	var h := delta / float(steps)
	for i in steps:
		v += (-freq * freq * (x - goal) - 2.0 * damping * freq * v) * h
		x += v * h
	return [x, v]


## Sits them down now, wherever the camera is (seated, grips and feet
## set first): for someone posed once and then held (TrafficOccupants),
## who'd otherwise keep the standing pose, legs through the car's floor,
## if they were sat down out past draw_distance, where _process poses
## nobody.
func pose_seated() -> void:
	if skeleton != null and seated:
		_seated_pose()


## Hips and knees bent at right angles, back against the seat, hands on
## the wheel and turning it a little with the steering.
func _seated_pose() -> void:
	skeleton.set_bone_pose_position(BodyBuilder.HIPS, _rest[BodyBuilder.HIPS])
	_rot(BodyBuilder.HIPS, Vector3.ZERO)
	_rot(BodyBuilder.SPINE, Vector3(0.12, 0.0, 0.0))
	_rot(BodyBuilder.CHEST, Vector3(0.0, 0.0, 0.0))
	skeleton.set_bone_pose_scale(BodyBuilder.CHEST, Vector3.ONE)
	_rot(BodyBuilder.NECK, Vector3(-0.1, 0.0, 0.0))
	_rot(BodyBuilder.HEAD, Vector3(0.0, seated_steer * 0.15, 0.0))
	skeleton.set_bone_pose_scale(BodyBuilder.HEAD, Vector3.ONE * (0.001 if hide_head else 1.0))
	for side in 2:
		var leg := BodyBuilder.UPPER_LEG_L if side == 0 else BodyBuilder.UPPER_LEG_R
		if ground_sit:
			_rot(leg, Vector3(1.45, 0.0, (-0.14 if side == 0 else 0.14)))
			_rot(leg + 1, Vector3(-0.18, 0.0, 0.0))
			_rot(leg + 2, Vector3(-0.35, 0.0, 0.0))
		elif seated_feet.size() == 2:
			_reach_leg(side, seated_feet[side])
		else:
			_rot(leg, Vector3(1.4, 0.0, (-0.08 if side == 0 else 0.08)))
			_rot(leg + 1, Vector3(-1.25, 0.0, 0.0))
			_rot(leg + 2, Vector3(0.1, 0.0, 0.0))
		var arm := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
		if ground_sit:
			_rot(arm, Vector3(-0.55, 0.0, (0.35 if side == 0 else -0.35)))
			_rot(arm + 1, Vector3(0.1, 0.0, 0.0))
		elif seated_grips.size() == 3:
			_reach_arm(side, seated_grips[side], seated_grips[2])
		else:
			var turn := seated_steer * (0.25 if side == 0 else -0.25)
			_rot(arm, Vector3(0.95 + turn, 0.0, (0.03 if side == 0 else -0.03)))
			_rot(arm + 1, Vector3(0.55, 0.0, 0.0))
	rotation.z = 0.0


## Leaning out of a passenger window (on top of the seated pose): the hips
## turn toward the window, the body tips out over the sill and twists the
## rest of the way to the aim, the head follows it. Big, simple shapes, so
## it reads from a chase camera: someone is hanging out of that car.
func _lean_out_pose() -> void:
	var e := smoothstep(0.0, 1.0, seated_lean)
	var side := signf(seated_side) if seated_side != 0.0 else 1.0
	# How far round the aim is, from the window's way (straight out is
	# -side * PI/2 from ahead): the hips take a little, the spine and chest
	# the rest, as far as a body twists (about 70 degrees each way).
	var out_yaw := -side * PI * 0.5
	var hips_yaw := out_yaw * 0.35 * e
	var twist := clampf(angle_difference(hips_yaw, seated_aim_yaw), -1.25, 1.25) * e
	_rot(BodyBuilder.HIPS, Vector3(0.0, hips_yaw, -side * 0.12 * e))
	_rot(BodyBuilder.SPINE, Vector3(0.12 * (1.0 - e) + _aim_pitch * 0.15 * e, twist * 0.5, -side * 0.34 * e))
	_rot(BodyBuilder.CHEST, Vector3(_aim_pitch * 0.15 * e, twist * 0.5, -side * 0.14 * e))
	var look := _aim_pitch * 0.5 * _aim_t
	_rot(BodyBuilder.NECK, Vector3(-0.1 * (1.0 - e) + look * 0.4, 0.0, side * 0.2 * e))
	_rot(BodyBuilder.HEAD, Vector3(look * 0.6, 0.0, side * 0.15 * e))
	# The marker points the way the chest faces, and a little further
	# toward the aim (the hands make up the rest), so the arms stay on it.
	var chest_yaw := hips_yaw + twist
	_gun_yaw = chest_yaw + clampf(angle_difference(chest_yaw, seated_aim_yaw), -0.3, 0.3) * e


## Two-bone reach: where the middle joint goes so a limb of lengths l1 and
## l2 from `root` touches `target`, bending toward `pole`.
static func _two_bone(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var to := target - root
	var d := clampf(to.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.004)
	var dir := to.normalized()
	var a := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var perp := (pole - dir * pole.dot(dir)).normalized()
	var mid := root + dir * a + perp * h
	return [mid, root + dir * d, perp]


## Global rotation that turns a bone pointing along `rest` (its rest
## direction; every bone's rest basis is the identity) to point along `to`.
static func _aim(rest: Vector3, to: Vector3) -> Basis:
	return Basis(Quaternion(rest.normalized(), to.normalized()))


## _aim, then turned round its length so its front (rest -Z) faces `front`
## as near as it can: a thigh and shin twisted with the knee, so the knee
## bends the way it points. (Pointed only, a leg kept the twist it had
## standing straight, and with the knee turned out in a turn or a
## sidestep it bent sideways under the skin: Joe's "jelly".)
static func _aim_facing(rest: Vector3, to: Vector3, front: Vector3) -> Basis:
	var b := _aim(rest, to)
	var d := to.normalized()
	var have := b * Vector3.FORWARD
	have -= d * have.dot(d)
	var want := front - d * front.dot(d)
	if have.length_squared() < 1e-6 or want.length_squared() < 1e-6:
		return b
	return Basis(d, have.signed_angle_to(want, d)) * b


## How a hand sits on the steering wheel (_reach_arm): turned round the
## rim from "back of the hand straight out" toward the driver (radians),
## the rim's centre from the hand's middle toward the palm, and how far
## past the wrist it is (m, at the kit's size).
const GRIP_ROLL := 0.75
const GRIP_PALM := 0.02
const GRIP_ALONG := 0.105

## Put a hand on the steering wheel: the rim through the fist, the back of
## the hand out and toward the driver, the knuckles over the front of the
## rim, the fingers round it to the hub's side and the index finger and
## thumb on top, elbows down and a little out. The whole hand is turned
## to the rim, not just pointed at it: a hand only pointed takes whatever
## twist the arm leaves it, and hovers beside the rim palm up.
func _reach_arm(side: int, grip: Vector3, hub: Vector3) -> void:
	var up := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var shoulder := chest * _rest[up]
	var l1 := _rest[up + 1].length()
	var l2 := _rest[up + 2].length()
	var out := -1.0 if side == 0 else 1.0
	# The wheel's own directions at this grip: toward the driver (n), out
	# from the hub (r) and along the rim, upward (t).
	var other: Vector3 = seated_grips[1 - side] if seated_grips.size() == 3 else grip + Vector3.RIGHT * -out
	var n := (grip - hub).cross(other - hub).normalized()
	if n.z < 0.0:
		n = -n
	var r := (grip - hub)
	r = (r - n * r.dot(n)).normalized()
	var t := n.cross(r)
	if t.y < 0.0:
		t = -t
	# The hand's frame on the rim: the back of the hand (u), wrist to
	# knuckles (d), and the index finger's side (-t: up the rim).
	var u := r * cos(GRIP_ROLL) + n * sin(GRIP_ROLL)
	var d := (-n * cos(GRIP_ROLL) + r * sin(GRIP_ROLL)).normalized()
	var wrist := grip + u * GRIP_PALM * _k - d * GRIP_ALONG * _k
	var ik := _two_bone(shoulder, wrist, l1, l2, Vector3(out * 0.6, -1.0, 0.3))
	var elbow: Vector3 = ik[0]
	var g_up := _aim(_rest[up + 1], elbow - shoulder)
	var g_low := _aim(_rest[up + 2], ik[1] - elbow)
	# The kit's hand at rest: along the arm, the back of the hand out to
	# the side, the thumb and index finger toward the front (-z).
	var d0 := _rest[up + 2].normalized()
	var u0 := Vector3(-d0.y, d0.x, 0.0).normalized()
	if u0.x * out < 0.0:
		u0 = -u0
	var rest_b := Basis(d0, u0, d0.cross(u0))
	# Both hands come out with the index finger up the rim (t): the
	# left's index side is d0 x u0, the right's little finger's.
	var g_hand := Basis(d, u, d.cross(u)) * rest_b.inverse()
	skeleton.set_bone_pose_rotation(up, (chest.basis.inverse() * g_up).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(up + 1, (g_up.inverse() * g_low).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(up + 2, (g_low.inverse() * g_hand).get_rotation_quaternion())


## Where the marker is held, in the skeleton's space: up at the right
## shoulder, the muzzle `pitch` radians up. `t` below 1 holds it lower and
## tipped down, on its way up.
func _marker_xform(pitch: float, t: float) -> Transform3D:
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var mid := chest * ((_rest[BodyBuilder.UPPER_ARM_L] + _rest[BodyBuilder.UPPER_ARM_R]) * 0.5)
	var p := lerpf(-0.9, pitch, smoothstep(0.0, 1.0, t)) + _recoil * 0.07
	# Turned with the chest when leaning out of a window (_gun_yaw); on
	# foot the whole body turns, so it's straight ahead.
	var turn := Basis(Vector3.UP, _gun_yaw)
	var dir := turn * Vector3(0.0, sin(p), -cos(p))
	var up := turn * Vector3(0.0, cos(p), sin(p))
	var right := turn * Vector3.RIGHT
	var ahead := float(MarkerModel.spec(weapon_id).get("shoulder", 0.24))
	var at := mid + right * 0.1 * _k - up * 0.13 * _k + dir * (ahead - 0.035 * _recoil) * _k
	return Transform3D(Basis(right, up, -dir), at)


## The recoil and the flinch, eased each posed frame.
func _step_hits(delta: float) -> void:
	var rc := _bouncy(_recoil, _recoil_vel, 0.0, 30.0, 0.5, delta)
	_recoil = clampf(rc[0], -0.6, 2.5)
	_recoil_vel = rc[1]
	if _pump_t >= 0.0:
		_pump_t += delta
		if _pump_t > 0.5:
			_pump_t = -1.0
	_wind_t = move_toward(_wind_t, 1.0 if throw_hold and _throw_u < 0.0 else 0.0, delta / 0.22)
	if _throw_u >= 0.0:
		_throw_u += delta / 0.55
		if _throw_u >= 1.0:
			_throw_u = -1.0
			_wind_t = 0.0
	var fx := _bouncy(_flinch.x, _flinch_vel.x, 0.0, 22.0, 0.45, delta)
	var fy := _bouncy(_flinch.y, _flinch_vel.y, 0.0, 22.0, 0.45, delta)
	_flinch = Vector2(fx[0], fy[0])
	_flinch_vel = Vector2(fx[1], fy[1])
	_flinch_head = move_toward(_flinch_head, 0.0, delta * 6.0)


## How far up the marker comes for a reload when not aiming (0..1 of the
## raise, see _marker_xform).
const RELOAD_READY := 0.8

## The reload: the left hand leaves the foregrip and, for each load the
## weapon takes (MarkerModel.spec: a pod for the markers, two for the
## Lobbyist, four bombs for Tourist Season), takes one off the left of
## the belt, brings it up and tips a pod into the hopper (with a shake to
## get the last balls out) or pushes a bomb into the drum, then goes back
## to the foregrip. Keyed on `reload` (0..1).
func _reload_pose(gun: Transform3D) -> void:
	if _reload_t <= 0.001 or _marker == null:
		if _pod != null:
			_pod.visible = false
		return
	var spec := MarkerModel.spec(weapon_id)
	var kind := str(spec.get("reload", "pod"))
	var loads := maxi(1, int(spec.get("loads", 1)))
	var p := clampf(reload, 0.0, 1.0) if reload >= 0.0 else 1.0
	var hips := skeleton.get_bone_global_pose(BodyBuilder.HIPS)
	var fore: Vector3 = spec["foregrip"]
	var top: Vector3 = spec["hopper_top"]
	var grip := gun * (fore + Vector3(-0.025, -0.01, 0.0))
	var belt := hips * Vector3(-0.17 * _k, -0.03 * _k, 0.04 * _k)
	var dir := -gun.basis.z
	var bomb := kind == "bomb"
	# Over the hopper's mouth, or just behind the drum's open chamber.
	var over := gun * (top + (Vector3(-0.02, 0.0, 0.09) if bomb else Vector3(-0.03, 0.15, 0.02)))
	var into := gun * (top + Vector3(0.0, 0.0, 0.01)) if bomb else over
	var hand: Vector3
	var pod_up := 1.0 # 1 the pod upright, -1 tipped into the hopper (a bomb: 0 along the drum)
	var holding := false
	# Out to the belt at the start and back to the grip at the end; each
	# load in its share of the middle.
	var lead := 0.18 if loads == 1 else 0.1
	var tail := 0.18 if loads == 1 else 0.1
	if p < lead:
		hand = grip.lerp(belt, smoothstep(0.0, lead, p))
	elif p > 1.0 - tail:
		var k := smoothstep(1.0 - tail, 1.0, p)
		hand = (into if bomb else over).lerp(grip, k)
		pod_up = 0.0 if bomb else -1.0 + 2.0 * k
	else:
		var span := (1.0 - lead - tail) / float(loads)
		var q := fposmod(p - lead, span) / span
		var first := p - lead < span
		# (The first starts at the belt; the rest go back down for another.)
		var from := belt if first else (into if bomb else over)
		if q < 0.22:
			hand = from.lerp(belt, smoothstep(0.0, 0.22, q))
			pod_up = 1.0 if first or not bomb else 0.0
			holding = q > 0.15
		elif q < 0.5:
			var k := smoothstep(0.22, 0.5, q)
			hand = belt.lerp(over, k)
			pod_up = 1.0 - (1.0 if bomb else 2.0) * k
			holding = true
		elif bomb:
			# Pushed home into the chamber, the thumb behind it.
			var k := smoothstep(0.5, 0.8, q)
			hand = over.lerp(into, k)
			pod_up = 0.0
			holding = q < 0.82
		else:
			# Pouring: a little shake to get the last balls out.
			hand = over + Vector3.UP * 0.012 * sin(q * 90.0)
			pod_up = -1.0
			holding = q < 0.95
	# Blend in and out with the pose's weight, so it never snaps.
	hand = grip.lerp(hand, smoothstep(0.0, 1.0, _reload_t))
	var turn := Basis(Vector3.UP, _gun_yaw)
	var fingers := (Vector3.DOWN * 0.6 + dir * 0.4 + turn * Vector3.RIGHT * 0.3).normalized()
	_hand_to(0, hand, fingers, turn * Vector3(-0.6, -1.0, 0.2))
	holding = holding and reload >= 0.0
	if holding and _pod == null:
		_pod = MeshInstance3D.new()
		_pod.name = "PaintPod"
		skeleton.add_child(_pod)
	if _pod != null and _pod_kind != kind:
		_pod_kind = kind
		_pod.mesh = MarkerModel.bomb_mesh() if bomb else MarkerModel.pod_mesh()
	if _pod != null:
		_pod.visible = holding
		if holding:
			if bomb:
				# Nose first along the drum once it's up to it; upright in the
				# fingers off the belt.
				var axis := (Vector3.UP * maxf(pod_up, 0.0) + dir * (1.0 - maxf(pod_up, 0.0))).normalized()
				var side := axis.cross(dir if absf(axis.dot(dir)) < 0.95 else Vector3.UP).normalized()
				var b := Basis(side, axis, side.cross(axis)).orthonormalized()
				_pod.transform = Transform3D(b, hand - axis * MarkerModel.BOMB_LENGTH * 0.3)
			else:
				# Open end down into the hopper when tipped; the lid end in the
				# palm.
				var axis := (Vector3.UP * pod_up + dir * 0.25).normalized()
				var side := axis.cross(dir).normalized()
				if side.length_squared() < 0.01:
					side = Vector3.RIGHT
				var b := Basis(side, axis, side.cross(axis)).orthonormalized()
				_pod.transform = Transform3D(b, hand - axis * MarkerModel.POD_LENGTH * 0.5)


## Put a hand at `target` (in the skeleton's space), the fingers pointing
## along `fingers`, the elbow bending toward `pole`.
func _hand_to(side: int, target: Vector3, fingers: Vector3, pole: Vector3) -> void:
	var up := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var shoulder := chest * _rest[up]
	var l1 := _rest[up + 1].length()
	var l2 := _rest[up + 2].length()
	var ik := _two_bone(shoulder, target, l1, l2 + 0.07 * _k, pole)
	var elbow: Vector3 = ik[0]
	var reach: Vector3 = ik[1]
	var g_up := _aim(_rest[up + 1], elbow - shoulder)
	var g_low := _aim(_rest[up + 2], reach - elbow)
	var g_hand := _aim(_rest[up + 2], fingers)
	skeleton.set_bone_pose_rotation(up, (chest.basis.inverse() * g_up).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(up + 1, (g_up.inverse() * g_low).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(up + 2, (g_low.inverse() * g_hand).get_rotation_quaternion())


## Bone rotations [upper arm, forearm, hand] for holding the marker at
## `gun`: the right hand a fist round the grip, the left round the
## foregrip (MarkerModel.spec; on the Farmhand the pump's fore-end, from
## underneath, `pump` m back along it).
func _aim_arm(side: int, gun: Transform3D, pump := 0.0) -> Array:
	var spec := MarkerModel.spec(weapon_id)
	var x := gun.basis.x
	var y := gun.basis.y
	var dir := -gun.basis.z
	var turn := Basis(Vector3.UP, _gun_yaw)
	if side == 1:
		var at: Vector3 = spec.get("grip", Vector3(0.0, -0.03, 0.018))
		var along: Vector3 = spec.get("grip_axis", Vector3(0.0, -1.0, 0.22))
		return _fist_arm(1, gun * at, gun.basis * along, x, dir - y * 0.3, turn * Vector3(0.7, -1.0, 0.25))
	var fore: Vector3 = spec["foregrip"]
	var fore_axis: Vector3 = spec.get("fore_axis", Vector3.DOWN)
	var rod := gun * (fore + Vector3(0.0, 0.0, pump))
	if fore_axis.y == 0.0:
		# Along the barrel: cupped underneath, the fingers up round the far side.
		return _fist_arm(0, rod, gun.basis * fore_axis, -x * 0.45 - y, x + y * 0.4, turn * Vector3(-0.3, -1.0, 0.1))
	# Round a vertical grip from the left, the fingers across its front.
	return _fist_arm(0, rod, gun.basis * fore_axis, -x + dir * 0.35, x + dir * 0.45, turn * Vector3(-0.3, -1.0, 0.1))


## Bone rotations [upper arm, forearm, hand] for a fist round a rod at
## `rod` (the skeleton's space) running along `axis`: the back of the hand
## toward `out` and the knuckles toward `ahead`, as near as the rod lets
## them, the elbow bending toward `pole`. The whole hand is turned to the
## rod (as on the steering wheel, _reach_arm), not just pointed at it.
func _fist_arm(side: int, rod: Vector3, axis: Vector3, out: Vector3, ahead: Vector3, pole: Vector3) -> Array:
	var up := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var shoulder := chest * _rest[up]
	var l1 := _rest[up + 1].length()
	var l2 := _rest[up + 2].length()
	var a := axis.normalized()
	var u := (out - a * out.dot(a)).normalized()
	var d := a.cross(u)
	if d.dot(ahead) < 0.0:
		d = -d
	var wrist := rod + u * GRIP_PALM * _k - d * GRIP_ALONG * _k
	var ik := _two_bone(shoulder, wrist, l1, l2, pole)
	var elbow: Vector3 = ik[0]
	var g_up := _aim(_rest[up + 1], elbow - shoulder)
	var g_low := _aim(_rest[up + 2], ik[1] - elbow)
	var sgn := -1.0 if side == 0 else 1.0
	var d0 := _rest[up + 2].normalized()
	var u0 := Vector3(-d0.y, d0.x, 0.0).normalized()
	if u0.x * sgn < 0.0:
		u0 = -u0
	var rest_b := Basis(d0, u0, d0.cross(u0))
	var g_hand := Basis(d, u, d.cross(u)) * rest_b.inverse()
	return [
		(chest.basis.inverse() * g_up).get_rotation_quaternion(),
		(g_up.inverse() * g_low).get_rotation_quaternion(),
		(g_low.inverse() * g_hand).get_rotation_quaternion(),
	]


## Put a foot on its spot on the floor: knee up and forward, sole flat.
func _reach_leg(side: int, ankle: Vector3) -> void:
	var leg := BodyBuilder.UPPER_LEG_L if side == 0 else BodyBuilder.UPPER_LEG_R
	var hips := skeleton.get_bone_global_pose(BodyBuilder.HIPS)
	var hip := hips * _rest[leg]
	var l1 := _rest[leg + 1].length()
	var l2 := _rest[leg + 2].length()
	var out := -1.0 if side == 0 else 1.0
	var ik := _two_bone(hip, ankle, l1, l2, Vector3(out * 0.12, 0.6, -1.0))
	var knee: Vector3 = ik[0]
	var foot: Vector3 = ik[1]
	var g_up := _aim_facing(_rest[leg + 1], knee - hip, ik[2])
	var g_low := _aim_facing(_rest[leg + 2], foot - knee, ik[2])
	# The foot keeps its rest direction (flat, toes forward), toes lifted a
	# little onto the pedal.
	var g_foot := Basis(Vector3.RIGHT, 0.25)
	skeleton.set_bone_pose_rotation(leg, (hips.basis.inverse() * g_up).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(leg + 1, (g_up.inverse() * g_low).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(leg + 2, (g_low.inverse() * g_foot).get_rotation_quaternion())


func _rot(bone: int, euler: Vector3) -> void:
	skeleton.set_bone_pose_rotation(bone, Quaternion.from_euler(euler))


# --- getting in and out of seats -------------------------------------------------------------

## s to climb in (from standing at the door to sat down) and out.
const CLIMB_IN := 1.6
const CLIMB_OUT := 1.4
## How fast they walk the last bit to the door first (m/s).
const CLIMB_WALK := 1.6


## True while getting into or out of a seat: the owner keeps them where
## they are until it's done.
func climbing() -> bool:
	return _climb_u >= 0.0 or _cross_u >= 0.0


## Already put in a seat (the model's parent sat there, as if seated): climb
## in from where they were standing, `from` (world, usually their spot by
## the door before they were moved), past `door` (world: the door, on the
## ground) instead of appearing there. As people do: stood in the doorway
## facing forward, the inside foot in over the sill, ducking under the roof
## and lowered onto the seat with the outside foot still on the ground,
## then that leg in after. Does nothing if the door's not beside the seat
## (the model just sits).
## `via` (world: the model as it would sit there): in by another seat's
## door, then over the console into this one (the passenger's door to
## drive).
func climb_in(from: Vector3, door: Vector3, via: Variant = null) -> void:
	var parent := get_parent() as Node3D
	if parent == null or not parent.is_inside_tree() or skeleton == null:
		return
	var inv := parent.global_transform.affine_inverse()
	var seat := Transform3D.IDENTITY
	if via is Transform3D:
		seat = inv * (via as Transform3D)
		seat.basis = seat.basis.orthonormalized()
	var d := seat.affine_inverse() * (inv * door)
	if not _climb_ok(d):
		return
	var f := seat.affine_inverse() * (inv * from)
	f.y = d.y
	_cross_u = -1.0
	_then_cross = via is Transform3D
	_climb_seat = seat
	_climb_door = d
	_climb_from = f
	_climb_walk = minf(Vector2(f.x - d.x, f.z - d.z).length() / CLIMB_WALK, 1.2)
	_climb_yaw0 = 0.0
	if _climb_walk < 0.15:
		_climb_walk = 0.0
	else:
		_climb_yaw0 = atan2(-(d.x - f.x), -(d.z - f.z))
	_climb_u = 0.0
	_climb_dir = 1.0
	_door_car(door, null)
	_climb_setup(null)
	_cl_have_start = false
	_climb_place()


## Already moved out (the model's parent standing beside the car): climb
## out from the seat they were in, `seat` (the model's world transform as
## it sat), to standing here: the way in backwards (the outside leg out
## onto the ground, up out of the seat holding the door frame, the inside
## leg out last). Does nothing if here isn't beside that seat (out the back
## of a van): they just stand up.
func climb_out(seat: Transform3D, car: Node3D = null) -> void:
	var parent := get_parent() as Node3D
	if parent == null or not parent.is_inside_tree() or skeleton == null:
		return
	var local := parent.global_transform.affine_inverse() * seat
	local.basis = local.basis.orthonormalized()
	var d := local.affine_inverse() * Vector3.ZERO
	if not _climb_ok(d):
		return
	_climb_seat = local
	_climb_door = d
	_climb_walk = 0.0
	# Standing, they face the way their parent does.
	var fwd := local.basis.inverse() * Vector3.FORWARD
	_climb_yaw0 = atan2(-fwd.x, -fwd.z)
	# A moment for the door to open first.
	_climb_u = 1.0 + CLIMB_DOOR
	_climb_dir = -1.0
	_door_car(parent.global_position, car)
	_climb_setup(car)
	_climb_place()


## s of the climb out (as a share of it) the door takes to swing open
## before they move.
const CLIMB_DOOR := 0.14


## The car whose door they're at, if it has doors that open (a seat's car
## is found from the seat), and which side it's on.
func _door_car(door: Vector3, car: Node3D) -> void:
	_climb_car = null
	var n: Node = car if car != null else get_parent()
	while n != null and not n.has_method("set_door"):
		n = n.get_parent()
	if n == null or not bool(n.call("has_doors")):
		return
	_climb_car = n as Node3D
	_climb_car_side = signf((_climb_car.global_transform.affine_inverse() * door).x)


## How open the door is along the climb: in, it swings open as they reach
## it and shut once they're in; out, it opens before they move and they
## shut it once they're out.
func _door_amount() -> float:
	var u := _climb_u
	if _climb_walk > 0.0:
		return 0.0
	if _climb_dir > 0.0:
		return smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.93, 1.0, u))
	return (1.0 - smoothstep(1.0, 1.0 + CLIMB_DOOR, u)) * smoothstep(0.06, 0.26, u)


## Stop climbing where they are (whatever the owner does next decides).
func end_climb() -> void:
	if _climb_u < 0.0:
		return
	_climb_u = -1.0
	_feet_ok = false
	if _climb_car != null and is_instance_valid(_climb_car):
		_climb_car.call("set_door", _climb_car_side, 0.0)
	_climb_car = null
	transform = Transform3D.IDENTITY if _climb_dir < 0.0 else _climb_seat
	_target_speed = 0.0
	if _then_cross and _climb_dir > 0.0:
		# In by the other door: now over into this seat.
		_then_cross = false
		_start_cross(_climb_seat)
	_then_cross = false


## The door has to be out to one side of the seat, near it.
static func _climb_ok(door: Vector3) -> bool:
	return absf(door.x) > 0.3 and absf(door.x) < 2.4 and absf(door.z) < 1.6 and absf(door.y) < 1.3


func _climb_step(delta: float) -> void:
	if _climb_walk > 0.0:
		_climb_walk -= delta
		var d := Vector2(_climb_door.x - _climb_from.x, _climb_door.z - _climb_from.z).length()
		_target_speed = CLIMB_WALK if d > 0.05 else 0.0
		if _climb_walk <= 0.0:
			_climb_walk = 0.0
			_target_speed = 0.0
			_climb_capture_feet()
	else:
		_target_speed = 0.0
		_climb_u += _climb_dir * delta / (CLIMB_IN if _climb_dir > 0.0 else CLIMB_OUT)
		if _climb_u >= 1.0 and _climb_dir > 0.0 or _climb_u <= 0.0 and _climb_dir < 0.0:
			end_climb()
			return
	if _climb_car != null and is_instance_valid(_climb_car):
		_climb_car.call("set_door", _climb_car_side, _door_amount())
	_climb_place()


## Where the body is along the climb, in the seated frame: across to the
## sill with the back to the seat, down onto it, in, and round to face
## ahead (the legs swing in over the sill with the turn).
func _climb_place() -> void:
	var u := clampf(_climb_u, 0.0, 1.0)
	var d := _climb_door
	var side := signf(d.x)
	var p: Vector3
	var yaw := 0.0
	if _climb_walk > 0.0:
		# The few steps to the door, facing the way they go.
		var total := minf(Vector2(_climb_from.x - d.x, _climb_from.z - d.z).length() / CLIMB_WALK, 1.2)
		var w := 1.0 - _climb_walk / maxf(total, 0.01)
		p = _climb_from.lerp(d, w)
		var go := d - _climb_from
		if Vector2(go.x, go.z).length() > 0.05:
			yaw = atan2(-go.x, -go.z)
	else:
		# Into the doorway, facing forward and a little in (the door opens).
		var a := smoothstep(0.0, CL_STAND, u)
		p = d.lerp(_cl_stand, a)
		yaw = lerp_angle(_climb_yaw0, _cl_yaw, a)
		# Across and down onto the seat, turning to face ahead.
		# (Sideways, the way they face: the hips lead, sliding onto the
		# seat as they come down.)
		var c := smoothstep(0.34, 0.72, u)
		p = Vector3(lerpf(p.x, 0.0, c), lerpf(p.y, 0.0, smoothstep(0.36, 0.74, u)), lerpf(p.z, 0.0, c))
		yaw = lerp_angle(yaw, 0.0, smoothstep(0.4, 0.76, u))
	_cl_yaw_now = yaw
	_cl_p_now = p
	transform = _climb_seat * Transform3D(Basis(Vector3.UP, yaw), p)


# --- over the console, from one front seat to the other ------------------------------------------

## s to climb across.
const CROSS_TIME := 1.3
var _cross_u := -1.0
var _cross_from := Transform3D.IDENTITY # the seat they came from (the parent's space)
var _cross_feet0: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # the parent's space
var _cross_feet1: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _then_cross := false


## Already put in this seat (the model's parent sat here): climb over from
## the other front seat, `from` (world: the model as it sat there),
## instead of appearing here. Hips up and across over the console, ducked
## under the roof, the near leg over first, then the other.
func climb_across(from: Transform3D) -> void:
	var parent := get_parent() as Node3D
	if parent == null or not parent.is_inside_tree() or skeleton == null:
		return
	end_climb()
	var local := parent.global_transform.affine_inverse() * from
	local.basis = local.basis.orthonormalized()
	if local.origin.length() > 2.0 or local.origin.length() < 0.2:
		return
	_start_cross(local)


## Stop climbing across, sat where they're going.
func end_cross() -> void:
	if _cross_u < 0.0:
		return
	_cross_u = -1.0
	transform = Transform3D.IDENTITY


func _start_cross(from: Transform3D) -> void:
	_cross_from = from
	# Where the feet are now (it's been sitting there, or just sat), and
	# where they go here: the pedals in the driver's seat, or the seated
	# pose's spots.
	var started := transform
	for i in 2:
		var f := skeleton.get_bone_global_pose(BodyBuilder.FOOT_L if i == 0 else BodyBuilder.FOOT_R).origin
		_cross_feet0[i] = started * f
	transform = Transform3D.IDENTITY
	_seated_pose()
	for i in 2:
		_cross_feet1[i] = skeleton.get_bone_global_pose(BodyBuilder.FOOT_L if i == 0 else BodyBuilder.FOOT_R).origin
	var n: Node = get_parent()
	while n != null and not n is Car:
		n = n.get_parent()
	if n != null:
		var c := n as Car
		var to_here := (get_parent() as Node3D).global_transform.affine_inverse() * c.global_transform
		var pedals: Array[Vector3] = []
		for pp: Vector3 in c.pedal_points():
			var at := to_here * pp
			if absf(at.x) < 0.4 and absf(at.y - 0.4 * _k) < 0.5:
				pedals.append(at)
		if pedals.size() == 2:
			_cross_feet1 = pedals
	_cross_u = 0.0
	transform = _cross_from
	_feet_ok = false


func _cross_step(delta: float) -> void:
	_cross_u += delta / CROSS_TIME
	if _cross_u >= 1.0:
		end_cross()
		_seated_pose()
		return
	var u := _cross_u
	var across := _cross_from.origin # from here to the parent's origin
	var dir := signf(-across.x) if absf(across.x) > 0.01 else 1.0 # the way they go (the parent's x)
	# The hips: up off the seat and over the console, down into this seat.
	var m := smoothstep(0.15, 0.75, u)
	var lift := sin(PI * clampf((u - 0.1) / 0.75, 0.0, 1.0))
	var p := across.lerp(Vector3.ZERO, m) + Vector3(0.0, 0.1 * _k * lift, 0.0)
	transform = Transform3D(_cross_from.basis.slerp(Basis.IDENTITY, m), p)
	_seated_pose()
	# Ducked under the roof, leaning the way they go, a little turned to it.
	var duck := lift
	_bend(BodyBuilder.SPINE, Vector3(0.12 - 0.35 * duck, dir * -0.25 * duck, -dir * 0.15 * duck), 1.0)
	_bend(BodyBuilder.CHEST, Vector3(-0.15 * duck, dir * -0.15 * duck, -dir * 0.1 * duck), 1.0)
	_bend(BodyBuilder.NECK, Vector3(-0.1 - 0.15 * duck, 0.0, 0.0), 1.0)
	_bend(BodyBuilder.HEAD, Vector3(0.1 * duck, dir * -0.3 * duck, 0.0), 1.0)
	# The legs: the one on the side they're going over first, then the
	# other, knees up over the console.
	var hips := Transform3D(Basis(skeleton.get_bone_pose_rotation(BodyBuilder.HIPS)), skeleton.get_bone_pose_position(BodyBuilder.HIPS))
	var to_skel := transform.affine_inverse()
	var lead := 1 if dir > 0.0 else 0
	var console := maxf(_cross_feet0[0].y, _cross_feet1[0].y) + 0.25 * _k
	for i in 2:
		var t0 := 0.15 if i == lead else 0.45
		var e := smoothstep(t0, t0 + 0.4, u)
		var at := _arc(_cross_feet0[i], _cross_feet1[i], e, console)
		var sgn := -1.0 if i == 0 else 1.0
		var pole := Vector3(sgn * 0.15, 0.4 + 0.8 * sin(PI * e), -1.0)
		var foot := (to_skel.basis.orthonormalized() * Basis.from_euler(Vector3(0.12, 0.0, 0.0))).orthonormalized()
		_leg_ik(i, hips, to_skel * at, foot, pole)
	# Hands: one ahead on the far seat's back, taking the weight, the other
	# pushing off the seat they're leaving.
	var lead_arm := BodyBuilder.UPPER_ARM_R if dir > 0.0 else BodyBuilder.UPPER_ARM_L
	var push_arm := BodyBuilder.UPPER_ARM_L if dir > 0.0 else BodyBuilder.UPPER_ARM_R
	var w := lift
	_bend(lead_arm, Vector3(0.7, 0.0, dir * 0.9), w)
	_bend(lead_arm + 1, Vector3(0.3, 0.0, 0.0), w)
	_bend(push_arm, Vector3(-0.2, 0.0, dir * 0.35), w)
	_bend(push_arm + 1, Vector3(0.15, 0.0, 0.0), w)


## Share of the climb spent getting into the doorway.
const CL_STAND := 0.14
## Worked out at the start of a climb, in the seated frame (the model's
## space as it sits; -Z ahead, the door out to one side): the car's side,
## the floor, where they stand in the doorway and which way, and where the
## feet end up in the footwell.
var _cl_skin_x := 0.0
var _cl_floor := 0.0
var _cl_stand := Vector3.ZERO
var _cl_yaw := 0.0
var _cl_seat_feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _cl_start_feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _cl_have_start := false
var _cl_yaw_now := 0.0
var _cl_p_now := Vector3.ZERO


## The car's side (from the car, or a guess from the door spot), the floor
## (from where the feet go sitting) and the spot in the doorway.
func _climb_setup(car: Node3D) -> void:
	var d := _climb_door
	var side := signf(d.x)
	var n: Node = car if car != null else get_parent()
	while n != null and not n is Car:
		n = n.get_parent()
	_cl_skin_x = d.x - side * 0.3 * _k
	var pedals: Array[Vector3] = []
	if n != null and is_inside_tree():
		var c := n as Car
		var seat_w: Transform3D = (get_parent() as Node3D).global_transform * _climb_seat
		var to_seat := seat_w.affine_inverse()
		var skin := to_seat * (c.global_transform * Vector3(side * float(c.shape["width"]) * 0.5, 0.0, 0.0))
		# (Only if the door spot's outside it: a seat across the car
		# climbing out of the other side's door keeps the guess.)
		if signf(skin.x) == side and absf(skin.x) < absf(d.x):
			_cl_skin_x = skin.x
		# The driver's feet go on the pedals (if this is the driver's seat).
		for pp: Vector3 in c.pedal_points():
			var at := to_seat * (c.global_transform * pp)
			if absf(at.x) < 0.4 and absf(at.y - 0.4 * _k) < 0.5:
				pedals.append(at)
	# Where the feet go sitting: getting out, where they are (it's been
	# sitting); getting in, on the pedals, or the seated pose, posed once to
	# see.
	if _climb_dir > 0.0:
		_seated_pose()
	for s in 2:
		_cl_seat_feet[s] = skeleton.get_bone_global_pose(BodyBuilder.FOOT_L if s == 0 else BodyBuilder.FOOT_R).origin
		if _climb_dir > 0.0 and pedals.size() == 2:
			_cl_seat_feet[s] = pedals[s]
	_cl_floor = minf(_cl_seat_feet[0].y, _cl_seat_feet[1].y) - ANKLE_UP * _k
	# In the doorway, a step out from the sill, beside the seat; facing
	# forward and turned a little toward the car. (Getting out, they end
	# where their spot is.)
	if _climb_dir > 0.0:
		_cl_stand = Vector3(_cl_skin_x + side * 0.3 * _k, d.y, 0.1 * _k)
	else:
		_cl_stand = d
	_cl_yaw = side * 0.4


## Where the feet were as the walk to the door ended (the seated frame).
func _climb_capture_feet() -> void:
	for s in 2:
		var f := skeleton.get_bone_global_pose(BodyBuilder.FOOT_L if s == 0 else BodyBuilder.FOOT_R).origin
		_cl_start_feet[s] = _climb_seat.affine_inverse() * (transform * f)
	_cl_have_start = true


## The legs along the climb (IK to each foot's spot): into the doorway;
## the inside foot over the sill onto the floor; the outside one stays on
## the ground, a step nearer the sill, while the hips go across and down;
## then it comes in after, knee up over the sill. Getting out is the same
## run backwards.
func _climb_legs(u: float, side: float) -> void:
	var d := _climb_door
	var inside := 1 if side < 0.0 else 0 # the leg nearer the middle of the car
	var lat := Basis(Vector3.UP, _cl_yaw) * Vector3.RIGHT
	var lat0 := Basis(Vector3.UP, _climb_yaw0) * Vector3.RIGHT
	var up := Vector3(0.0, ANKLE_UP * _k, 0.0)
	var sill := _cl_floor + 0.14 * _k
	var a := smoothstep(0.0, CL_STAND, u)
	var to_skel := transform.affine_inverse() * _climb_seat
	var hips := Transform3D(Basis(skeleton.get_bone_pose_rotation(BodyBuilder.HIPS)), skeleton.get_bone_pose_position(BodyBuilder.HIPS))
	for s in 2:
		var sgn := -1.0 if s == 0 else 1.0
		var ground := _cl_stand + lat * sgn * 0.11 * _k + up
		var start := _cl_start_feet[s] if _cl_have_start and _climb_dir > 0.0 else d + lat0 * sgn * 0.11 * _k + up
		var pos := start.lerp(ground, a)
		pos.y += 0.06 * _k * sin(PI * a) * clampf(start.distance_to(ground) / (0.15 * _k), 0.0, 1.0)
		var in_car := 0.0 # 0 the foot flat on the ground, 1 sat
		var knee_up := 0.0
		if s == inside:
			# Over the sill onto the floor just inside, then across to
			# where it goes sitting.
			var floor_at := Vector3(_cl_skin_x - side * 0.25 * _k, _cl_floor + ANKLE_UP * _k, -0.1 * _k)
			var e := smoothstep(CL_STAND, 0.4, u)
			pos = _arc(pos, floor_at, e, sill)
			var f := smoothstep(0.45, 0.85, u)
			pos = pos.lerp(_cl_seat_feet[s], f)
			in_car = e
			knee_up = sin(PI * e)
		else:
			# A step nearer the sill as the hips go in, then in after them.
			var near := Vector3(_cl_skin_x + side * 0.16 * _k, d.y + ANKLE_UP * _k, -0.05 * _k)
			pos = _arc(pos, near, smoothstep(0.36, 0.5, u), pos.y + 0.05 * _k)
			var e := smoothstep(0.7, 0.93, u)
			pos = _arc(pos, _cl_seat_feet[s], e, sill + 0.08 * _k)
			in_car = e
			knee_up = sin(PI * e)
		var target := to_skel * pos
		# Flat on the ground the way they stand; in the car, toes ahead.
		var ground_yaw := lerp_angle(_climb_yaw0, _cl_yaw, a)
		var basis := to_skel.basis.orthonormalized() * Basis.from_euler(Vector3(0.12 * in_car, lerp_angle(ground_yaw, 0.0, in_car), 0.0))
		var pole := Vector3(sgn * 0.15, 0.3 + 0.9 * knee_up, -1.0)
		_leg_ik(s, hips, target, basis.orthonormalized(), pole)


## From `from` to `to` by `e`, lifted on the way to clear `over` (a height).
func _arc(from: Vector3, to: Vector3, e: float, over: float) -> Vector3:
	var p := from.lerp(to, e)
	var mid := lerpf(from.y, to.y, 0.5)
	p.y += maxf(0.0, over + ANKLE_UP * _k - mid) * sin(PI * e)
	return p


## A leg to put its ankle at `target` (skeleton space) with the foot turned
## `foot` (skeleton space), the knee bending toward `pole`.
func _leg_ik(side: int, hips: Transform3D, target: Vector3, foot: Basis, pole: Vector3) -> void:
	var leg := BodyBuilder.UPPER_LEG_L if side == 0 else BodyBuilder.UPPER_LEG_R
	var hip := hips * _rest[leg]
	var ik := _two_bone(hip, target, _rest[leg + 1].length(), _rest[leg + 2].length(), pole)
	var knee: Vector3 = ik[0]
	var ankle: Vector3 = ik[1]
	var g_up := _aim_facing(_rest[leg + 1], knee - hip, ik[2])
	var g_low := _aim_facing(_rest[leg + 2], ankle - knee, ik[2])
	skeleton.set_bone_pose_rotation(leg, (hips.basis.inverse() * g_up).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(leg + 1, (g_up.inverse() * g_low).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(leg + 2, (g_low.inverse() * foot).get_rotation_quaternion())


## The body along the climb, over the standing pose: sitting down as the
## hips go onto the seat, ducking under the roof, the door-side hand up
## on the door frame, and the knees lifted to swing the legs in.
func _climb_blend() -> void:
	if _climb_walk > 0.0:
		# The last few steps: a hand out for the handle.
		_door_hand(smoothstep(0.35, 0.05, _climb_walk), false)
		return
	var u := clampf(_climb_u, 0.0, 1.0)
	var side := signf(_climb_door.x)
	var sit := smoothstep(0.4, 0.8, u)
	# Ducking under the roof as the hips go in: the head tips toward the
	# middle of the car (under the roof's edge), a little forward, not a
	# dive at the dashboard.
	var duck := sin(PI * clampf((u - 0.3) / 0.5, 0.0, 1.0))
	var w_body := maxf(sit, duck)
	skeleton.set_bone_pose_position(BodyBuilder.HIPS, _rest[BodyBuilder.HIPS])
	var to := {
		BodyBuilder.HIPS: [Vector3.ZERO, 1.0],
		BodyBuilder.SPINE: [Vector3(0.12 * sit - 0.2 * duck, 0.0, side * 0.12 * duck), w_body],
		BodyBuilder.CHEST: [Vector3(-0.12 * duck, 0.0, side * 0.2 * duck), w_body],
		BodyBuilder.NECK: [Vector3(-0.1 - 0.1 * duck, 0.0, side * 0.1 * duck), w_body],
		BodyBuilder.HEAD: [Vector3(0.1 * duck, side * -0.25 * duck, 0.0), w_body],
	}
	for s in 2:
		var out := -1.0 if s == 0 else 1.0
		var arm := BodyBuilder.UPPER_ARM_L if s == 0 else BodyBuilder.UPPER_ARM_R
		if signf(out) == side:
			# The door side's hand up on the door frame while ducking in.
			to[arm] = [Vector3(0.95 + 1.2 * duck, 0.0, out * (0.03 + 0.45 * duck)), w_body]
			to[arm + 1] = [Vector3(0.55 + 0.4 * duck, 0.0, 0.0), w_body]
		else:
			# The other on the seat, taking the weight.
			to[arm] = [Vector3(0.95 * sit - 0.3 * duck, 0.0, out * (0.03 + 0.25 * duck)), w_body]
			to[arm + 1] = [Vector3(0.55, 0.0, 0.0), w_body]
	for b: int in to:
		var e: Array = to[b]
		skeleton.set_bone_pose_rotation(b, skeleton.get_bone_pose_rotation(b).slerp(Quaternion.from_euler(e[0]), e[1]))
	_climb_legs(u, side)
	# The door-side hand takes hold of the top of the door frame, just
	# behind the windscreen pillar, and keeps it there while they lower
	# themselves in (a fixed point on the car, not a wave in the air).
	var grip_w := smoothstep(0.2, 0.34, u) * (1.0 - smoothstep(0.72, 0.86, u))
	if grip_w > 0.001:
		var frame := Vector3(_cl_skin_x - side * 0.04 * _k, 1.5 * _k, -0.32 * _k)
		var at := transform.affine_inverse() * (_climb_seat * frame)
		var fingers := transform.basis.inverse() * (_climb_seat.basis * Vector3(-side * 0.3, 0.2, -1.0).normalized())
		var pole := transform.basis.inverse() * (_climb_seat.basis * Vector3(side, -1.0, 0.2))
		_hand_blend(0 if side < 0.0 else 1, at, fingers.normalized(), pole, grip_w)
	# The door: pulled open by its handle and shut from inside by the pull
	# on the door card, getting in; pushed open from inside and shut behind
	# them, getting out.
	if _climb_dir > 0.0:
		_door_hand(1.0 - smoothstep(0.1, 0.2, u), false)
		_door_hand(smoothstep(0.86, 0.92, u) * (1.0 - smoothstep(0.98, 1.0, u)), true)
	else:
		var v := _climb_u # past 1 while the door opens
		_door_hand(smoothstep(1.0 + CLIMB_DOOR, 1.0 + CLIMB_DOOR * 0.6, v) * smoothstep(0.9, 1.0, v), true)
		_door_hand(smoothstep(0.36, 0.28, v) * smoothstep(0.0, 0.1, v), false)


## A hand on the door's handle (`inside`: the pull on the door card, with
## the hand on the door's side; outside, the hand toward the car), by `e`.
func _door_hand(e: float, inside: bool) -> void:
	if e <= 0.001 or _climb_car == null or not is_instance_valid(_climb_car):
		return
	var side := _climb_car_side
	var handle: Vector3 = _climb_car.call("door_handle", side, inside)
	if handle == Vector3.INF:
		return
	var to_skel := skeleton.global_transform.affine_inverse()
	var cb := _climb_car.global_basis
	var hand := (0 if side < 0.0 else 1) if inside else (1 if side < 0.0 else 0)
	var at := to_skel * handle
	# Fingers round the pull, pointing into the door; the elbow down and out.
	var into := to_skel.basis * (cb * Vector3(-side, -0.3, 0.0))
	var pole := to_skel.basis * (cb * Vector3(side, -1.0, 0.3))
	_hand_blend(hand, at, into.normalized(), pole, e)


# --- busy hands --------------------------------------------------------------------------------

## The business end of what's in the right hand (the bottle's or the
## nozzle's spray), world space, while a task with one is showing: its
## origin and -Z the way it points.
func prop_tip() -> Transform3D:
	return skeleton.global_transform * _tip if skeleton != null else global_transform


## Where a held hose runs over the body (world): from the nozzle's
## coupling back over the shoulder or under the arm to the small of the
## back, where it hangs down to the ground behind. Empty unless holding one.
func hose_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if skeleton == null or _task_t <= 0.001 or not _task_now.begins_with("hose"):
		return out
	for p: Vector3 in _hose_pts:
		out.append(skeleton.global_transform * p)
	return out


## Eases between tasks (out of the old one, into the new), poses the one
## showing on top of whatever the body's doing, and shows its props.
func _task_pose(delta: float, sitting: bool) -> void:
	if task != _task_now:
		_task_t = move_toward(_task_t, 0.0, delta / 0.22)
		if _task_t <= 0.0:
			_task_now = task
	else:
		_task_t = move_toward(_task_t, 1.0 if task != "" else 0.0, delta / 0.35)
	var e := smoothstep(0.0, 1.0, _task_t)
	var props := ["", ""]
	_hose_pts.clear()
	if _task_now != "" and e > 0.001:
		var legs := not sitting and _climb_u < 0.0
		match _task_now:
			"radio":
				props = _radio_pose(e)
			"notepad":
				props = _notepad_pose(e)
			"phone":
				props = _phone_pose(e)
			"call":
				props = _call_pose(e)
			"arms_crossed":
				props = _arms_crossed_pose(e)
			"kneel", "rinse":
				if legs:
					props = _kneel_pose(e, _task_now == "rinse")
			"hose_drag":
				if legs:
					props = _hose_drag_pose(e)
			"hose":
				if legs:
					props = _hose_pose(e)
	for s in 2:
		# (A server draws nothing: no props.)
		var want: String = "" if TrafficDensity.server else props[s]
		var mi := _props[s]
		if want == "":
			if mi != null:
				mi.visible = false
			continue
		if mi == null:
			mi = MeshInstance3D.new()
			mi.name = "HandProp%s" % ("L" if s == 0 else "R")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			WorldLod.limit(mi, 0.4, 60.0)
			skeleton.add_child(mi)
			_props[s] = mi
		mi.mesh = HandProps.mesh(want)
		mi.visible = true


## A prop held in hand `s` at `xf` (skeleton space).
func _prop_at(s: int, xf: Transform3D) -> void:
	if _props[s] != null:
		_props[s].transform = xf


## `task_at` in the skeleton's space (or a point `ahead` m in front at
## chest height when there's none).
func _task_local(ahead := 1.5) -> Vector3:
	if task_at == Vector3.INF:
		return Vector3(0.0, 1.0 * _k, -ahead)
	return skeleton.global_transform.affine_inverse() * task_at


## A hand to `target` as _hand_to does, blended from where the arm is by `e`.
func _hand_blend(side: int, target: Vector3, fingers: Vector3, pole: Vector3, e: float) -> void:
	var up := BodyBuilder.UPPER_ARM_L if side == 0 else BodyBuilder.UPPER_ARM_R
	var was: Array[Quaternion] = []
	for b in 3:
		was.append(skeleton.get_bone_pose_rotation(up + b))
	_hand_to(side, target, fingers, pole)
	for b in 3:
		skeleton.set_bone_pose_rotation(up + b, was[b].slerp(skeleton.get_bone_pose_rotation(up + b), e))


## A bone turned on from where it is, by `e`.
func _bend(bone: int, euler: Vector3, e: float) -> void:
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(Quaternion.from_euler(euler), e))


## Where a point on the chest is now (the chest's own space, as a 1.75 m
## person: -Z is the front of the chest).
func _on_chest(p: Vector3) -> Vector3:
	return skeleton.get_bone_global_pose(BodyBuilder.CHEST) * (p * _k)


func _radio_pose(e: float) -> Array:
	# The mic's on the left shoulder strap: the left hand presses it, the
	# head turns down to it.
	_bend(BodyBuilder.NECK, Vector3(-0.12, 0.2, 0.1), e)
	_bend(BodyBuilder.HEAD, Vector3(-0.15, 0.3, 0.12), e)
	var mic := _on_chest(Vector3(-0.08, 0.1, -0.15))
	_hand_blend(0, mic, Vector3(0.85, 0.35, -0.2).normalized(), Vector3(-0.6, -1.0, 0.1), e)
	return ["", ""]


func _notepad_pose(e: float) -> Array:
	_bend(BodyBuilder.NECK, Vector3(-0.3, 0.0, 0.0), e)
	_bend(BodyBuilder.HEAD, Vector3(-0.3, 0.05, 0.0), e)
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var pad := chest * (Vector3(-0.04, -0.12, -0.3) * _k)
	# The pad tipped up toward the face, top away.
	var pad_b := chest.basis * Basis(Vector3.RIGHT, 0.75) * Basis(Vector3.UP, 0.25)
	_hand_blend(0, pad + pad_b * Vector3(-0.02, -0.02, 0.04), (pad_b * Vector3(0.6, 0.0, -0.8)).normalized(), Vector3(-0.8, -1.0, 0.2), e)
	# The pen scribbles across the page.
	var scrib := Vector3(sin(_t * 7.0) * 0.022 + 0.01, 0.0, sin(_t * 11.3) * 0.012 - 0.01)
	var pen_at := pad + pad_b * (scrib + Vector3(0.0, 0.03, 0.0))
	_hand_blend(1, pen_at + pad_b * Vector3(0.03, 0.04, 0.03), (pad_b * Vector3(-0.5, -0.5, -0.6)).normalized(), Vector3(1.0, -1.0, 0.3), e)
	_prop_at(0, Transform3D(pad_b, pad))
	var pen_b := Basis.looking_at((pen_at - (pen_at + pad_b * Vector3(0.05, 0.08, 0.06))).normalized(), pad_b.y)
	_prop_at(1, Transform3D(pen_b, pen_at - pen_b.z * 0.07))
	return ["notepad", "pen"]


func _phone_pose(e: float) -> Array:
	_bend(BodyBuilder.NECK, Vector3(-0.35, 0.0, 0.0), e)
	_bend(BodyBuilder.HEAD, Vector3(-0.3, 0.0, 0.0), e)
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var at := chest * (Vector3(0.0, -0.14, -0.28) * _k)
	var b := chest.basis * Basis(Vector3.RIGHT, 0.85)
	for s in 2:
		var x := -0.035 if s == 0 else 0.035
		_hand_blend(s, at + b * Vector3(x, -0.012, 0.03), (b * Vector3(-x * 6.0, 0.0, -1.0)).normalized(), Vector3(x * 20.0, -1.0, 0.2), e)
	# A thumb's scroll now and then.
	_prop_at(1, Transform3D(b, at))
	return ["", "phone"]


func _call_pose(e: float) -> Array:
	_bend(BodyBuilder.HEAD, Vector3(0.05, -0.1, -0.15), e)
	var head := skeleton.get_bone_global_pose(BodyBuilder.HEAD)
	var ear := head * (Vector3(0.1, 0.07, 0.0) * _k)
	_hand_blend(1, ear + head.basis * Vector3(0.035, -0.05, -0.02), (head.basis * Vector3(-0.25, 1.0, -0.2)).normalized(), Vector3(0.5, -1.0, -0.6), e)
	# The other hand on the hip, the way you stand on hold.
	var hips := skeleton.get_bone_global_pose(BodyBuilder.HIPS)
	_hand_blend(0, hips * (Vector3(-0.19, 0.06, -0.02) * _k), Vector3(0.3, -0.8, -0.3).normalized(), Vector3(-1.0, 0.0, 0.6), e)
	var b := head.basis * Basis(Vector3.FORWARD, -PI * 0.5) * Basis(Vector3.RIGHT, -0.3)
	_prop_at(1, Transform3D(b, ear + head.basis * Vector3(0.012, -0.02, -0.03)))
	return ["", "phone"]


func _arms_crossed_pose(e: float) -> Array:
	_bend(BodyBuilder.SPINE, Vector3(0.06, 0.0, 0.0), e)
	_bend(BodyBuilder.HEAD, Vector3(0.08, 0.0, 0.06), e)
	_hand_blend(0, _on_chest(Vector3(0.15, -0.06, -0.2)), Vector3(1.0, 0.1, 0.25).normalized(), Vector3(-1.0, -1.2, -0.3), e)
	_hand_blend(1, _on_chest(Vector3(-0.15, -0.02, -0.23)), Vector3(-1.0, 0.15, 0.25).normalized(), Vector3(1.0, -1.2, -0.3), e)
	return ["", ""]


## Down on the right knee, the left foot forward, leaning in to whoever's
## on the ground; `rinse` with a spray bottle in the right hand.
func _kneel_pose(e: float, rinse: bool) -> Array:
	var hips := skeleton.get_bone_pose_position(BodyBuilder.HIPS)
	skeleton.set_bone_pose_position(BodyBuilder.HIPS, hips.lerp(_rest[BodyBuilder.HIPS] + Vector3(0.0, -0.43 * _k, 0.06 * _k), e))
	_bend(BodyBuilder.HIPS, Vector3(0.0, 0.0, 0.0), e)
	_bend(BodyBuilder.UPPER_LEG_L, Vector3(1.5, 0.0, -0.12), e)
	_bend(BodyBuilder.LOWER_LEG_L, Vector3(-1.5, 0.0, 0.0), e)
	_bend(BodyBuilder.FOOT_L, Vector3(0.0, 0.0, 0.0), e)
	_bend(BodyBuilder.UPPER_LEG_R, Vector3(-0.12, 0.0, 0.06), e)
	_bend(BodyBuilder.LOWER_LEG_R, Vector3(-1.45, 0.0, 0.0), e)
	_bend(BodyBuilder.FOOT_R, Vector3(0.7, 0.0, 0.0), e)
	var at := _task_local(0.9)
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var to := at - chest.origin
	var down := atan2(-to.y, Vector2(to.x, to.z).length())
	_bend(BodyBuilder.SPINE, Vector3(-0.28, 0.0, 0.0), e)
	_bend(BodyBuilder.CHEST, Vector3(-0.12, 0.0, 0.0), e)
	_bend(BodyBuilder.NECK, Vector3(-clampf(down, -0.3, 0.8) * 0.4 + 0.25, 0.0, 0.0), e)
	_bend(BodyBuilder.HEAD, Vector3(-clampf(down, -0.3, 0.8) * 0.3, 0.0, 0.0), e)
	chest = skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var sh_r := chest * _rest[BodyBuilder.UPPER_ARM_R]
	var dir := (at - sh_r).normalized()
	if not rinse:
		# The right hand on them (a shoulder, a wrist), the left on the knee.
		var reach := sh_r + dir * minf(sh_r.distance_to(at), 0.62 * _k)
		reach.y += sin(_t * 1.3) * 0.01
		_hand_blend(1, reach, dir, Vector3(0.8, -1.0, 0.0), e)
		_hand_blend(0, Vector3(-0.14 * _k, 0.57 * _k, -0.36 * _k), Vector3(0.1, -0.6, -0.8).normalized(), Vector3(-1.0, 0.0, 0.3), e)
		return ["", ""]
	# Rinsing: the bottle out at arm's length at them, squeezed in time
	# with the spray, the left hand out flat to keep it off their face.
	var squeeze := 0.012 * sin(_t * 16.0)
	var hand := sh_r + dir * (0.48 * _k + squeeze) + Vector3(0.0, -0.02, 0.0)
	var b := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
	_hand_blend(1, hand, (dir + Vector3.DOWN * 0.3).normalized(), Vector3(1.0, -1.0, 0.2), e)
	var sh_l := chest * _rest[BodyBuilder.UPPER_ARM_L]
	var dl := (at + Vector3.UP * 0.25 - sh_l).normalized()
	_hand_blend(0, sh_l + dl * 0.5 * _k, dl, Vector3(-1.0, -1.0, 0.0), e)
	var bottle := Transform3D(b, hand + b * Vector3(0.0, -0.04, 0.0))
	_prop_at(1, bottle)
	_tip = bottle * Transform3D(Basis.IDENTITY, HandProps.BOTTLE_TIP)
	return ["", "bottle"]


## Walking the hose out from the truck: over the right shoulder, both
## hands on it at the chest, leaning into the pull.
func _hose_drag_pose(e: float) -> Array:
	_bend(BodyBuilder.SPINE, Vector3(-0.22, 0.0, 0.0), e)
	_bend(BodyBuilder.CHEST, Vector3(-0.08, -0.15, 0.0), e)
	_bend(BodyBuilder.NECK, Vector3(0.25, 0.08, 0.0), e)
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var top := chest * (Vector3(0.13, 0.25, 0.02) * _k) # over the shoulder
	var r := chest * (Vector3(0.1, 0.12, -0.17) * _k)
	var l := chest * (Vector3(0.02, 0.0, -0.22) * _k)
	_hand_blend(1, r, Vector3(-0.2, -0.3, -0.9).normalized(), Vector3(1.0, -1.0, 0.0), e)
	_hand_blend(0, l, Vector3(0.6, -0.3, -0.7).normalized(), Vector3(-1.0, -1.0, 0.0), e)
	# The nozzle hangs off the front, pointing down.
	var nb := Basis.looking_at(Vector3(0.0, -1.0, -0.25).normalized(), Vector3.FORWARD)
	var noz := Transform3D(nb, l + Vector3(0.0, -0.06, -0.02))
	_prop_at(1, noz)
	_tip = noz * Transform3D(Basis.IDENTITY, HandProps.NOZZLE_TIP)
	var back := chest * (Vector3(0.12, -0.1, 0.16) * _k)
	_hose_pts = [noz * HandProps.NOZZLE_BACK, l, r, top, back]
	return ["", "nozzle"]


## On the nozzle: the left hand forward on the bale, the right on the
## pistol grip, the hose under the right arm. Aimed at `task_at`, braced
## (feet staggered, knees bent, leaning into it); with nowhere to aim, held
## low and pointed at the ground ahead, at the ready.
func _hose_pose(e: float) -> Array:
	var aimed := task_at != Vector3.INF
	var chest := skeleton.get_bone_global_pose(BodyBuilder.CHEST)
	var base := chest * (Vector3(0.11, -0.3, -0.24) * _k)
	var dir := Vector3(0.0, -0.75, -0.66).normalized()
	if aimed:
		var to := _task_local() - base
		var yaw := clampf(atan2(-to.x, -to.z), -0.5, 0.5)
		var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()) + 0.12, -0.6, 0.7)
		dir = Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		var brace := e
		var hips := skeleton.get_bone_pose_position(BodyBuilder.HIPS)
		skeleton.set_bone_pose_position(BodyBuilder.HIPS, hips.lerp(_rest[BodyBuilder.HIPS] + Vector3(0.0, -0.07 * _k, 0.02 * _k), brace))
		_bend(BodyBuilder.HIPS, Vector3(0.0, 0.25, 0.0), brace)
		_bend(BodyBuilder.UPPER_LEG_L, Vector3(0.5, 0.0, -0.1), brace)
		_bend(BodyBuilder.LOWER_LEG_L, Vector3(-0.45, 0.0, 0.0), brace)
		_bend(BodyBuilder.FOOT_L, Vector3(-0.05, 0.0, 0.0), brace)
		_bend(BodyBuilder.UPPER_LEG_R, Vector3(-0.35, 0.0, 0.12), brace)
		_bend(BodyBuilder.LOWER_LEG_R, Vector3(-0.3, 0.0, 0.0), brace)
		_bend(BodyBuilder.FOOT_R, Vector3(0.45, 0.0, 0.0), brace)
		_bend(BodyBuilder.SPINE, Vector3(-0.2, -0.15, 0.0), brace)
		_bend(BodyBuilder.CHEST, Vector3(-0.08, -0.1, 0.0), brace)
		_bend(BodyBuilder.NECK, Vector3(0.18, 0.12, 0.0), brace)
		_bend(BodyBuilder.HEAD, Vector3(0.05 + pitch * 0.3, 0.12, 0.0), brace)
		chest = skeleton.get_bone_global_pose(BodyBuilder.CHEST)
		base = chest * (Vector3(0.11, -0.3, -0.24) * _k)
		# The kick of the water: a little shake.
		base += Vector3(sin(_t * 23.0), sin(_t * 31.0), 0.0) * 0.004
	var nb := Basis.looking_at(dir, Vector3.UP)
	var noz := Transform3D(nb, base)
	var bale := noz * HandProps.NOZZLE_BALE
	var grip := noz * Vector3(0.0, -0.06, -0.03)
	_hand_blend(0, bale + nb * Vector3(-0.03, 0.03, 0.0), (nb * Vector3(0.6, -0.3, -0.5)).normalized(), Vector3(-1.0, -1.0, 0.2), e)
	_hand_blend(1, grip + nb * Vector3(0.025, 0.0, 0.01), (nb * Vector3(-0.3, -0.9, -0.2)).normalized(), Vector3(1.0, -0.6, 0.6), e)
	_prop_at(1, noz)
	_tip = noz * Transform3D(Basis.IDENTITY, HandProps.NOZZLE_TIP)
	var under := chest * (Vector3(0.21, -0.2, 0.02) * _k)
	var back := chest * (Vector3(0.16, -0.4, 0.15) * _k)
	_hose_pts = [noz * HandProps.NOZZLE_BACK, under, back]
	return ["", "nozzle"]


# --- construction ----------------------------------------------------------------------------

## Puts the body's mesh on (from the kit, shared by everyone dressed
## alike, in the person's own colours), as the person is made or changes
## clothes. None on a dedicated server (TrafficDensity.server), which draws
## nothing: the skeleton and pose (aim, seats, hits) are all it needs.
func _put_mesh() -> void:
	if TrafficDensity.server:
		return
	var look := {"skin": skin, "hair": hair, "hair_style": hair_style}
	look.merge(face_extras)
	var o := Outfit.complete(outfit)
	mesh_instance.mesh = PeopleKit.mesh(str(face_extras.get("body", "man")), PeopleKit.parts_for(look, o, armour_plates))
	PeopleKit.dress(mesh_instance, look, o)
	set_expression(expression)

func _builder() -> BodyBuilder:
	var look := {
		"skin": skin, "hair": hair, "top": top, "under": under, "bottom": bottom,
		"shoes": shoes, "hair_style": hair_style, "hat": hat, "armour": armour_plates,
	}
	if not outfit.is_empty():
		look["outfit"] = outfit
	look.merge(face_extras)
	return BodyBuilder.new(look, height, build)


func _build() -> void:
	_k = height / 1.75
	var builder := _builder()
	if outfit.is_empty():
		outfit = builder.outfit
	skeleton = builder.make_skeleton()
	add_child(skeleton)
	for i in skeleton.get_bone_count():
		_rest.append(skeleton.get_bone_rest(i).origin)
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "Body"
	_put_mesh()
	skeleton.add_child(mesh_instance)
	mesh_instance.skeleton = NodePath("..")
	# The kit's mesh is shared at 1.75 m; the skin scales it to them.
	mesh_instance.skin = PeopleKit.skin(skeleton, _k)
	rest_scale = _k
	if draw_distance > 0.0:
		mesh_instance.visibility_range_end = draw_distance
		mesh_instance.visibility_range_end_margin = 5.0
