class_name Car
extends RigidBody3D
## A drivable vehicle, simulated as a real body on sprung wheels: a car, a
## truck, a trailer, a forklift.
##
## The vehicle is a rigid body with weight, momentum and inertia; gravity,
## collisions and landings are the physics engine's. Each wheel has:
##   * a suspension spring and damper, found by a ray down to the road, which
##     holds the body up, lets it rock, dive, squat and lean, ride over curbs,
##     go light over a crest and leave the ground over a big enough one;
##   * a tyre, which grips along and across the road in proportion to the
##     weight pressing it down (so weight shifting between the wheels is what
##     makes a car understeer, oversteer or slide), and can only give so much
##     grip in all at once (a tyre spinning under power has less left for
##     cornering, which is what lets a rear-drive car step its tail out).
## The engine has a torque curve and drives through a gearbox with an
## automatic shift; top speed is wherever the engine's push meets the air.
##
## Off the pavement the ground matters (GroundMap): lawn and rough grass
## grip less and hold the car back a little; a farm field, a bog or sand
## lets the tyres sink in. A sunk tyre has to climb out of its own rut all
## the time, so it drags, more the deeper it is and the smaller the wheel;
## spinning it digs it deeper, and rolling on (or rocking back and forth)
## brings it up onto fresh ground again. Sunk past the car's ground
## clearance the underside drags in the mud as well. Big wheels, all-wheel
## drive and a high body get through; a small car crawls. Never quite
## stuck, though: at a crawl the ground never holds back more than the
## driven wheels can push.
##
## Wheels can stand on another vehicle (a car on a flatbed, a car rolling up
## a tow truck's deck): the tyre grips relative to that deck, and the deck
## feels the weight and the grip pushing back, so a loaded truck really is
## heavier and a car with its brakes on is carried along.
##
## A model has any number of axles (CarModels "axles"): a tandem rear, dual
## tyres, steering at the back (a forklift), no engine at all (a trailer),
## or landing legs that hold a trailer's nose up while it isn't hitched.
## Trucks and trailers couple (Coupling), carry loads that can be strapped
## down (TieDowns), and some have a working part (a tow truck's tilting deck
## and winch, a forklift's mast: VehicleTool).
##
## Every number comes from the model and its fitted parts (CarModels,
## CarParts), so performance parts can change any of it.
##
## Any vehicle carries a tow strap, and the big four-by-fours a winch on
## the front (CarModels "winch"): line_action hooks one to another
## vehicle, or the winch to a tree or post, to pull something out of the
## mud or itself (TowLine).
##
## Controls come from the driver (see PlayerController.enter_vehicle) through
## the input actions accelerate, brake_reverse, steer_left/right, handbrake.

signal crashed(impact_speed: float)
## A wheel hit something hard from below: a curb, a pothole, a landing
## (how fast the suspension was punched upward, m/s).
signal bumped(strength: float)
## A trailer was coupled on (true) or let go (false), by the tractor.
signal hitched(on: bool)
## The tow strap broke (pulled past TowLine.break_force), and it's off.
signal line_snapped
## The strap or cable snatched tight: how hard (N a second the pull rose).
signal line_yanked(rate: float)

## Which vehicle this is (an id in CarModels).
@export var model_id := "civique"
@export var paint := Color(0.2, 0.36, 0.34) ## body colour
## Performance parts fitted (ids in CarParts).
@export var parts: Array[String] = []
## A fleet's paint and kit (an id in CarModels.LIVERIES, e.g. "cps" for
## the town police), or "" for an ordinary car.
@export var livery := ""
## The fleet's number for this car, on its plate and sides.
@export var unit := 0
## Its licence plate: given one of its own when it's made if left empty
## (LicencePlate), a fleet's the fleet's letters and the unit number.
@export var plate := ""

## Which player owns this car ("" for nobody's: anyone can get in and
## drive it). A car owned by another player is locked to everyone else.
var owner_id := ""
## The player's own vehicle this is (its GameState.vehicles id), or "" for
## one that isn't kept: see OwnedCars.
var garage_id := ""
## True while a menu has the keys (a drive-thru's card): the driver's
## controls are ignored and the handbrake is on.
var controls_held := false
## Who is driving (the player while seated), or null when parked.
var driver: Node3D = null:
	set(v):
		driver = v
		continuous_cd = v != null
## A computer driver (CarAutopilot), or null for the player or parked. When
## set, the controls come from its `throttle`, `brake` (0..1, reverses once
## stopped, like the pedal), `steer` (-1..1, + is left) and `handbrake`
## instead of the input, and the car is driven, not parked.
var ai_controls: Object = null
## Speed along the way the vehicle points, m/s (negative when reversing).
var speed := 0.0
## The player's steering help (_assisted_lock) and traction help
## (_traction_help): -1 for whoever drives it from the keyboard or a pad,
## at the level they've picked in the Controls menu (DriveSettings: full,
## some or off; not the computer drivers, whose driving is tuned to the
## plain car), 1 always full, 2 always some, 0 never.
var steer_assist := -1
## Steering from a stick (_stick_steer): 1 always, 0 never, -1 (the usual)
## when the player drives with a controller. Tools set it.
var stick_steer := -1
var traction_assist := -1
## 0..1, how fast it's going (full at about 150 km/h), for the camera.
var run_amount := 0.0
var steer_angle := 0.0 ## radians, + is left
var yaw_rate := 0.0 ## radians per second, + is left
var plane_velocity := Vector2.ZERO ## (x, z) in m/s
## The engine and gearbox, for a rev counter or engine sound.
var rpm := 800.0
var gear := 1 ## 1 is first; -1 is reverse
## The player shifts (DriveSettings "manual"), with the clutch done for
## them; the computer drivers never do. A shift asked for (+1 up, -1 down)
## waits in `shift_request` until the gearbox is free.
var manual_gears := false
var shift_request := 0
## How many wheels are touching the ground.
var wheels_down := 4
## How hard the tyres are sliding, spinning or locked, 0 to 1 (the worst
## wheel): what the tyre squeal follows.
var skid := 0.0
var max_steer_degrees := 34.0
## What the ground is under the most weight (a GroundMap kind).
var ground := GroundMap.PAVED
## How soft that ground is, 0 (pavement) to 1 (mud), for the sounds.
var ground_soft := 0.0
## 0..1, how hard soft ground is holding the car back against what the
## driven wheels can push (1: crawling, the HUD suggests easing off).
var bogged := 0.0
## How muddy the body is, 0 to 1: builds up off the pavement, wears off
## slowly on it.
var dirt := 0.0
## The colour of that mud (sRGB).
var dirt_colour := Color(0.42, 0.2, 0.13)

var spec: Dictionary ## the driving settings, from CarParts.build_spec
var shape: Dictionary ## this model's measurements (CarModels)
var wheel_radius := 0.31 ## of the driven wheels
var seat: Node3D
## The steering wheel, turned with the front wheels (child of the body), or
## null for something nobody steers (a trailer).
var steering_wheel: Node3D

## False for things with no seat (trailers).
var drivable := true
## The vehicle pulling this one (a trailer's tractor), and the one this pulls.
var towed_by: Car = null
var towing: Car = null
## Parked with the brakes off, so it can be winched or pushed.
var free_rolling := false
## The trailer just dropped here: the jaws won't lock on it again by
## themselves until it's clear of the fifth wheel (or the hitch key is
## pressed), or uncoupling while stopped would couple it straight back.
var dropped: Car = null
## The working part, if this model has one (tow truck deck, forklift mast).
var tool: VehicleTool = null
## The light bar and siren, on a police car (else null).
var police: PoliceGear = null
## Straps holding loads on this vehicle's deck.
var tie_downs: TieDowns
## Collision shapes that loads sit on (for finding what to strap down).
var deck_shapes: Array[CollisionShape3D] = []
## The tow strap or winch cable from this vehicle, while it's hooked on.
var tow_line: TowLine = null

## Paint in the air intake (PaintCoverage, police paint): the share of the
## engine's push that gets through (2/3 from 80% coverage, less on a
## cough), and a stalled engine (100%) that pushes nothing at all. Only the
## drive force reads them.
var power_factor := 1.0
var stalled := false
## How much of their grip the tyres have (1 normally): a police paint strip
## (PaintStrip) takes most of it away for a couple of seconds.
var grip_factor := 1.0
## The body's mesh (what paint is drawn over: PaintCoverage).
var body_mesh: MeshInstance3D

## The brake actually applied this step (0..1) and the handbrake, which a
## trailer follows from its tractor.
var brake_applied := 0.0
var handbrake_on := false

var _body: Node3D
var _wheels: Array[Node3D] = [] # steering pivots, two per axle (left, right)
var _wheel_meshes: Array[Node3D] = [] # what spins (one or two tyres)
var _mounts: Array[Vector3] = [] # where each wheel's suspension ray starts (local)
var _radius: Array[float] = []
var _steer_factor: Array[float] = [] # 1 steers with the wheel, -1 the other way (rear steer), 0 fixed
var _drive_share: Array[float] = []
var _brake_share: Array[float] = []
var _is_front: Array[bool] = []
var _is_leg: Array[bool] = [] # trailer landing legs: hold it up only while unhitched
var _stiff_mul: Array[float] = []
var _travel_of: Array[float] = []
var _k_of: Array[float] = []
var _c_of: Array[float] = []
var _bump_k: Array[float] = []
## Each wheel's spring, damper and bump stop as designed, before they're
## fitted to the physics step (_limit_springs), and the share of the body
## each wheel carries: kept to fit them again when the step changes
## (physics_rate_changed).
var _k_design: Array[float] = []
var _c_design: Array[float] = []
var _corner_mass: Array[float] = []
var _half_tread: Array[float] = [] # half the width of the tyre (or pair of duals)
var _limited := false # spring limits worked out (see _limit_springs)
var _grip_m: Array[float] = [] # mass a tyre's grip can stop in one step without rocking the body
var _spin: Array[float] = []
var _compress: Array[float] = [] # metres of spring compression
var _wheel_drop: Array[float] = [] # wheel centre below its mount
var _static_load: Array[float] = [] # N each wheel carries at rest
var _hits: Array = []
var _loads: Array[float] = []
var _n := 4
var _wheel_mass := 300.0 # each wheel's share of the mass, for the brakes and the hold at a crawl
var _wheel_rot: Array[float] = [] # each wheel and tyre's own turning weight, as kg at the tread (WHEEL_ROT_MASS)
var _wheels_rot := 0.0 # all of them together
var _engine_inertia := 0.0 # the engine's turning parts, kg m^2 (ENGINE_INERTIA)
var _rot_mass := 0.0 # the engine's turning weight through the gear it's in, as kg at the tread (0 with the clutch out)
var _held_back := 0.0 # the air and the rolling tyres holding the car back this step (N)
var _ray := PhysicsRayQueryParameters3D.new()
## The wheels' mounts, half treads and ray lengths, for WheelProbe (made on
## the first step), and which wheels (landing legs folded up) it skips.
var _p_mounts := PackedVector3Array()
var _p_half := PackedFloat64Array()
var _p_reach := PackedFloat64Array()
var _p_skip := PackedByteArray()
var _has_legs := false
var _steer_in := 0.0
var _throttle := 0.0
var _brake := 0.0
var _handbrake := false
var _shift_timer := 0.0
## While this runs (s) the automatic won't shift down: the driven tyres were
## lit lately (spinning well ahead of the road), as in a drift (LIT_HOLD).
var _lit_hold := 0.0
var _shift_len := 0.0 # how long the shift under way takes, s
var _shift_from := 0.0 # the revs when it began: they fall (or blip up) from there to the new gear's
var _limiting := false
var _shown_gear := 0
## The revs as seen and heard, with the fall and blip through a shift
## (_show_revs); `rpm` is the engine's own, for the physics.
var shown_rpm := 800.0
var _shift_rpms: Array[float] = [] # shift_rpm(), worked out once
## The shift window never starts later than this share of the redline, so
## there's always a moment to see it before the limiter
## (about half a second in first). Most engines here pull hardest right up
## to the redline, as the real ones do, so this is usually where it starts.
const SHIFT_WINDOW_MAX := 0.9
## Starts as if it had been sitting a while, so a car placed far from the
## camera holds still from the first frame instead of falling before the
## street under it has loaded.
var _parked_time := 2.0
var _last_velocity := Vector3.ZERO
var _age := 0.0
var _builder: CarBuilder # a car's body builder (null for a truck)
var _steer_rest := Basis.IDENTITY
var _steer_radius := 0.185
## Height of the road under each tyre as the tyre feels it (world y), or NAN
## when it's off the ground. It follows what the rays find, but a tyre takes
## a moment to roll up or down a step, so a tyre sat right on a curb's edge
## doesn't flick between the road and the curb from one tick to the next.
var _ground_y: Array[float] = []
# Settings pulled out of the spec for speed.
var _travel := 0.13
var _anti_roll := 0.5
var _abs := false
var _has_engine := true
var _part_pivots := {} # part name -> Node3D holding that part's meshes
var _part_shapes := {} # part name -> Array of [CollisionShape3D, rest Transform3D]
var _legs_up := 0.0
var _lamps := {} # LampGlow kind -> its MeshInstance3D
var _slide: Array[float] = [] # how hard each tyre is sliding, 0..1 (smoke and marks)
var _fx_key: Array[String] = []
var _marking: Array[bool] = []
var _anchor: Array = [] # where a stopped, braked tyre's contact stuck (in what it stands on), or null
var _anchor_on: Array = []
var _kind: Array[int] = [] # GroundMap kind under each tyre
var _sink: Array[float] = [] # how far each tyre has sunk in (m)
var _wheel_spin: Array[float] = [] # how much faster than the ground a spinning tyre turns (m/s)
## Underside height at rest (m): exhaust, axles, sills.
var _belly := 0.2
## The body and near wheels, which get the mud overlay while dirty.
var _dirt_meshes: Array[GeometryInstance3D] = []
var _dirt_shown := -1.0
static var _mud_material: ShaderMaterial
## No engine sounds (a dedicated server: nobody's listening).
static var silent := false
static var _cam_pos := Vector3.INF
static var _cam_frame := -1
## Every car in the tree, kept up as they come and go (in addition to the
## "vehicles" group, which stays the list other code and the native side
## go by: a car held on a rollback's deck is taken out of the group, so
## code standing in for a group scan checks `listed()`). Cheaper than
## asking the tree for the group, which makes a new array each time.
static var all: Array[Car] = []
## The ones with a fifth wheel or a kingpin (tractors and trailers), for
## Coupling.nearest.
static var couplers: Array[Car] = []
var _all_index := -1
var _coupler := false
var _coupled_rids: Array[RID] = []
var _coupled_by := -1 ## instance ids of towed_by and towing for _coupled_rids
var _coupled_to := -1
var _ray_exclude: Array[RID] = []


## Where the camera is this physics step (looked up once a step for every
## car, not by each), or INF without one.
static func camera_position(n: Node) -> Vector3:
	var f := Engine.get_physics_frames()
	if f != _cam_frame:
		_cam_frame = f
		var cam := n.get_viewport().get_camera_3d()
		_cam_pos = cam.global_position if cam != null else Vector3.INF
	return _cam_pos
## On rails: a computer-driven car with nothing near it (town traffic,
## TrafficManager) is held as a kinematic body and placed along its route by
## its CarAutopilot each step, at the road's height with its springs at rest:
## no wheel rays, springs, tyres or steering to work out, the costly part of
## a car (about a quarter of a millisecond a step each on a desktop). It
## looks and drives the same: the driver's road manners (CivilDriving) set
## its speed and where in the lane it is, the wheels turn, the lamps light,
## the body leans into corners and dips braking. Anything about to touch it
## and it's let go as a real car, moving as it was (set_rail), its springs
## already where they'd settle, so there's nothing to see at the change.
var rail := false
## Set by the autopilot each step on rails: how hard it's slowing (m/s^2,
## for the brake lamps) and the lean (rad, + right side down) and dip
## (rad, + nose down) the body would have.
var rail_decel := 0.0
## And how fast it's driving it along (m/s): what it says it's doing while
## it settles (the body has no velocity of its own until then).
var rail_speed := 0.0
var _rail_settle := 0 ## steps left held static on going on rails (set_rail)
## Another player's car, online (OnlineCar): held on rails like near
## traffic, but placed each step from what its driver's game sends, and its
## revs, gear, pedals and steering shown as sent (net_show), not worked out.
var net_puppet := false
## Their horn, held (CarAudio reads it instead of this machine's horn key).
var net_horn := false
## How fast they say it's going (m/s): what it shows and tells traffic.
var net_velocity := Vector3.ZERO
## Resting: stopped with nobody driving, held still where it stands
## (frozen kinematic, its springs as they settled) until something comes
## near enough to touch it (Car._rest).
var resting := false
## No car rests: `-- --no-rest` in any tool, to compare.
static var rest_off := OS.get_cmdline_user_args().has("--no-rest")

## The springs, engine, brakes and tyres run natively (TcaCar, native/README.md)
## when the library's loaded; `-- --no-native` runs the GDScript here instead
## (to compare: the two must match).
static var native_physics := ClassDB.class_exists("TcaCar") and not OS.get_cmdline_user_args().has("--no-native")
var _native: Object = null

## A tow strap's length, and how close two tow points must be to put one on.
const STRAP_LENGTH := 9.0
## The long recovery strap from Maple Tire (GameState.items
## "recovery_strap"): the same, further.
const LONG_STRAP_LENGTH := 15.0
## How far the front winch reaches (m), how hard it pulls (N) and how
## fast it winds in (m/s): a twelve-thousand-pound truck winch.
const WINCH_REACH := 25.0
## A strap's pull rising faster than this (N/s) is a snatch you feel.
const LINE_YANK := 60000.0
var _yanking := false
const WINCH_FORCE := 53000.0
const WINCH_SPEED := 0.5

## How much harder a sunk tyre rolls: a share of its load per unit of
## (sink / wheel radius), the slope of the rut it keeps climbing out of.
const SINK_DRAG := 0.5
## A spinning tyre digs in this fast (m/s, spinning hard).
const DIG_RATE := 0.09
## Rolling on, a sunk tyre comes up this far (m) per metre travelled.
const CLIMB_OUT := 0.05
## A tyre dug into soft ground, pulled from outside (by a strap or a winch,
## its own engine not pushing): the mud's hold on it until it breaks out,
## times its weight, the ground's softness and how deep it's sunk (as a
## share of its radius); gone once it's rolling (0.6 m/s). An 8.8 t truck
## dug 20 cm into a bog holds about 50 kN more: more than a pickup can
## anchor against.
const STUCK_HOLD := 1.2
## A tyre spinning in mud pushes this much less (times the ground's softness).
const SPIN_LOSS := 0.35
## At a crawl the soft ground holds back no more than this share of what
## the driven wheels can push, so nothing gets stuck for good. (Not all of
## it: a car sunk deeper at one end is also climbing out of a hole.)
const CRAWL_RESERVE := 0.6


## Full name for the HUD, e.g. "Hanaka Civique".
func display_name() -> String:
	return CarModels.full_name(model_id, livery)


func _enter_tree() -> void:
	if _all_index < 0:
		_all_index = all.size()
		all.append(self)
	if _coupler and not couplers.has(self):
		couplers.append(self)


func _exit_tree() -> void:
	if _all_index >= 0:
		# Swapped out with the last one (the order doesn't matter).
		var last: Car = all[all.size() - 1]
		all[_all_index] = last
		last._all_index = _all_index
		all.resize(all.size() - 1)
		_all_index = -1
	if _coupler:
		couplers.erase(self)


## In the "vehicles" group, as a group scan would find it (Car.all holds
## every car in the tree, including one held on a rollback's deck).
func listed() -> bool:
	return is_in_group(&"vehicles")


func _ready() -> void:
	add_to_group("vehicles")
	spec = CarParts.build_spec(model_id, parts)
	shape = CarModels.shape_for(model_id, livery, unit)
	_coupler = shape.has("hitch") or shape.has("kingpin")
	if _coupler and not couplers.has(self):
		couplers.append(self)
	wheel_radius = float(shape["wheel_radius"])
	drivable = bool(shape.get("drivable", true))
	_has_engine = spec.get("engine") is Dictionary
	var body_spec: Dictionary = spec["body"]
	var sus: Dictionary = spec["suspension"]
	mass = float(body_spec["mass"])
	max_steer_degrees = float(spec["steering"]["max_degrees"])
	if _has_engine:
		var peak := 0.0
		for pt: Array in spec["engine"]["torque"]:
			peak = maxf(peak, float(pt[1]))
		_engine_inertia = float(spec["engine"].get("inertia", clampf(peak * ENGINE_INERTIA, ENGINE_INERTIA_RANGE.x, ENGINE_INERTIA_RANGE.y)))
	_abs = bool(spec["brakes"].get("abs", false))
	collision_layer = Layers.VEHICLES
	collision_mask = Layers.SOLID | Layers.BOUNDARY | Layers.VEHICLES | Layers.GROUND | Layers.CARGO
	# Continuous collision (no going through a wall or a car in one step at
	# speed) only while a player drives it, any player (the `driver` setter
	# keeps it so): it's a cast per step per body, and traffic goes slowly
	# enough not to need it. A player's car hitting traffic still finds the
	# contact, since one side of it is continuous.
	continuous_cd = driver != null
	can_sleep = false
	# No made-up damping: the car's own air drag, rolling resistance and
	# tyres are what slow it down.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.05
	var mat := PhysicsMaterial.new()
	# Low, so a car glances off a wall or another car instead of catching
	# and slewing round on it (tools/crash_feel.gd: grazing a wall at 25
	# degrees keeps about 82% of the speed, against 66% at 0.35). Load
	# floors set their own, so loads still grip a deck.
	mat.friction = float(shape.get("friction", 0.12))
	# A little spring in a crash, but none on a load floor (loads would
	# bounce on it for ever).
	mat.bounce = float(shape.get("bounce", 0.0 if shape.has("boxes") else 0.15))
	physics_material_override = mat
	# Wheels stand on the road, or on another vehicle's deck.
	_ray.collision_mask = Layers.GROUND | Layers.VEHICLES
	_ray.exclude = [get_rid()]

	var axles := _axles()
	# The front of the weight split is the steered axles (or the trailer's
	# legs); the rest is the back.
	var zf := 0.0
	var zr := 0.0
	var nf := 0
	var nr := 0
	for a: Dictionary in axles:
		if _axle_is_front(a):
			zf += float(a["z"])
			nf += 1
		else:
			zr += float(a["z"])
			nr += 1
	zf = zf / nf if nf > 0 else float(shape.get("front_axle", 0.0))
	zr = zr / nr if nr > 0 else float(shape.get("rear_axle", 0.0))
	var wf := float(body_spec["weight_front"])
	var cz := lerpf(zr, zf, wf)
	if nf == 0:
		wf = 0.0
		cz = zr
	elif nr == 0:
		wf = 1.0
		cz = zf
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, float(body_spec["cg_height"]), cz)

	_build_collision()
	_belly = _underside() * 0.6

	# Suspension: each wheel's static load, and springs tuned to bob at
	# spring_hz with the body (and half its rated payload) on them.
	_travel = float(sus["travel"])
	var g := 9.81
	var hz := float(sus["spring_hz"])
	_anti_roll = float(sus["anti_roll"])

	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	var meshes := _make_meshes()
	_truck_distant = meshes.get("distant")
	var mi := MeshInstance3D.new()
	mi.mesh = meshes["body"]
	_body.add_child(mi)
	_apply_paint(mi, "body")
	body_mesh = mi
	_dirt_meshes.append(mi)
	if meshes.get("detail") != null and (meshes["detail"] as Mesh).get_surface_count() > 0:
		# The interior and small parts: only drawn up close, no shadows.
		var dmi := MeshInstance3D.new()
		dmi.name = "Detail"
		_detail_mi = dmi
		dmi.mesh = meshes["detail"]
		_apply_paint(dmi, "detail")
		ModelLod.near_only(dmi)
		_body.add_child(dmi)
	if plate == "":
		var fleet := _unit_prefix(livery)
		plate = LicencePlate.random() if fleet == "" else (fleet if unit <= 0 else "%s %d" % [fleet, unit])
	if meshes.get("plate") != null:
		_body.add_child(LicencePlate.make(meshes["plate"], plate))
	# Brake and reversing lights and signals, lit while they're in use.
	var glow: Dictionary = meshes.get("lamps", {})
	for kind: String in glow:
		var lm := MeshInstance3D.new()
		lm.name = "Lamps_" + kind
		lm.mesh = glow[kind]
		lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lm.visibility_range_end = 250.0
		lm.visible = false
		_body.add_child(lm)
		_lamps[kind] = lm
	var part_meshes: Dictionary = meshes.get("parts", {})
	for pname: String in part_meshes:
		var pivot := _part_pivot(pname)
		var pm := MeshInstance3D.new()
		pm.mesh = part_meshes[pname]
		pivot.add_child(pm)
	if drivable:
		_steer_radius = float(shape.get("wheel_size", 0.185))
		var sw := MeshInstance3D.new()
		sw.name = "SteeringWheel"
		sw.mesh = CarBuilder.steering_wheel_mesh(_steer_radius)
		sw.transform = _steering_transform()
		ModelLod.near_only(sw)
		_steer_rest = sw.basis
		_body.add_child(sw)
		steering_wheel = sw
	seat = Node3D.new()
	seat.name = "DriverSeat"
	var sp: Array = shape["seat"]
	seat.position = Vector3(sp[0], sp[1], sp[2]) # driver sits on the left
	_body.add_child(seat)
	if shape.get("police", false):
		police = PoliceGear.new(self, _builder)
		_body.add_child(police)
	elif shape.has("beacons"):
		police = EmergencyGear.new(self)
		_body.add_child(police)

	# Wheels, two per axle.
	var drive_total := 0.0
	for a: Dictionary in axles:
		drive_total += _axle_drive(a)
	var spring_wheels := 0
	for a: Dictionary in axles:
		if not bool(a.get("leg", false)):
			spring_wheels += 2
	var corner_mass := (mass + float(body_spec.get("payload", 0.0)) * 0.5) / maxf(1.0, spring_wheels)
	var k := corner_mass * pow(TAU * hz, 2.0)
	var c := 2.0 * float(sus["damping"]) * sqrt(k * corner_mass)
	var bias := float(spec["brakes"]["front_bias"])
	var front_wheels := nf * 2 # carrying the front of the weight (legs too)
	var front_braked := 0
	var rear_wheels := 0
	for a: Dictionary in axles:
		if bool(a.get("leg", false)):
			continue
		if _axle_is_front(a):
			front_braked += 2
		else:
			rear_wheels += 2
	for a: Dictionary in axles:
		var r := float(a.get("radius", wheel_radius))
		var width := float(a.get("width", shape.get("wheel_width", 0.2)))
		var th := float(a.get("track_half", shape.get("track_half", 0.8)))
		var leg := bool(a.get("leg", false))
		var front := _axle_is_front(a)
		var dual := bool(a.get("dual", false))
		var travel := float(a.get("travel", 0.06 if leg else _travel))
		for s: float in [-1.0, 1.0]:
			_is_front.append(front)
			_is_leg.append(leg)
			_radius.append(r)
			_travel_of.append(travel)
			_steer_factor.append(float(a.get("steer", 0.0)))
			_drive_share.append(_axle_drive(a) / drive_total * 0.5 if drive_total > 0.0 else 0.0)
			if leg:
				_brake_share.append(0.0)
			elif front_braked > 0 and rear_wheels > 0:
				_brake_share.append(bias / front_braked if front else (1.0 - bias) / rear_wheels)
			else:
				_brake_share.append(1.0 / maxf(1.0, front_braked + rear_wheels))
			var share := wf / front_wheels if front else (1.0 - wf) / maxi(1, rear_wheels)
			_static_load.append(mass * g * share)
			_k_of.append(k * (3.0 if leg else 1.0))
			_c_of.append(c * (2.0 if leg else 1.0))
			_k_design.append(_k_of[_k_of.size() - 1])
			_c_design.append(_c_of[_c_of.size() - 1])
			var corner := mass * share
			_corner_mass.append(corner)
			_bump_k.append(_bump_for(_bump_k.size()))
			_stiff_mul.append(1.6 if dual else 1.0)
			_half_tread.append(width * (1.06 if dual else 0.5))
			# The ray starts where the wheel centre sits at full bump.
			_mounts.append(Vector3(th * s, r + travel, float(a["z"])))
			var pivot := Node3D.new()
			pivot.position = Vector3(th * s, r, float(a["z"]))
			add_child(pivot)
			var spinner := Node3D.new()
			pivot.add_child(spinner)
			if leg:
				# Landing legs: the foot is drawn with the trailer; nothing spins.
				pass
			else:
				var style: String = shape.get("wheel_style", "steel6" if shape.has("axles") else "alloy10")
				# Full detail up close, a simpler wheel further off (duals
				# are one mesh), mirrored so the hubcap faces out.
				var dual_off := width * 0.56 if dual else 0.0
				for lod: bool in [false, true]:
					var w := MeshInstance3D.new()
					w.mesh = CarBuilder.wheel_mesh(r, width, style, lod, dual_off)
					if CarBuilder.HANDMADE_WHEELS.has(style):
						# Turned round, not mirrored: its tyre's lettering reads
						# the right way on both sides.
						w.rotation.y = PI if s < 0.0 else 0.0
					else:
						w.scale = Vector3(s, 1.0, 1.0)
					if lod:
						ModelLod.far_only(w, ModelLod.WHEEL_RANGE)
					else:
						w.visibility_range_end = ModelLod.WHEEL_RANGE
						w.visibility_range_end_margin = ModelLod.MARGIN
						_dirt_meshes.append(w)
					spinner.add_child(w)
				# The brake behind it steers with the wheel but doesn't spin;
				# hidden behind the spokes, so only drawn up close.
				var brake := MeshInstance3D.new()
				brake.mesh = CarBuilder.brake_mesh(r, width, style, Color.html(shape.get("caliper", "#333333")))
				ModelLod.near_only(brake, ModelLod.WHEEL_RANGE)
				brake.scale = Vector3(s, 1.0, 1.0)
				brake.position.x = -width * 0.56 * s if dual else 0.0 # behind the inner tyre
				pivot.add_child(brake)
			_wheels.append(pivot)
			_wheel_meshes.append(spinner)
	_n = _mounts.size()
	_wheel_mass = mass / maxf(1.0, spring_wheels)
	for i in _n:
		_spin.append(0.0)
		_compress.append(0.0)
		_wheel_drop.append(_travel_of[i])
		_hits.append(null)
		_loads.append(0.0)
		_anchor.append(null)
		_anchor_on.append(null)
		_ground_y.append(NAN)
		_grip_m.append(_wheel_mass)
		_slide.append(0.0)
		_marking.append(false)
		_kind.append(GroundMap.PAVED)
		_sink.append(0.0)
		_wheel_spin.append(0.0)
		_wheel_rot.append(WHEEL_ROT_MASS * _radius[i] * _radius[i] / 0.09 if not _is_leg[i] else 0.0)
		_wheels_rot += _wheel_rot[i]
		_fx_key.append("%d/%d" % [get_instance_id(), i])
	wheels_down = _n
	_add_distant()
	if not drive_modes().is_empty():
		set_drive_mode(drive_modes()[0])

	if _has_engine and not silent:
		add_child(CarAudio.new())
	tie_downs = TieDowns.new()
	tie_downs.name = "TieDowns"
	add_child(tie_downs)
	var tool_kind := str(shape.get("tool", ""))
	if tool_kind != "":
		tool = VehicleTool.make(tool_kind)
		tool.name = "Tool"
		add_child(tool)
		tool.setup(self)
	if _has_engine and (str(shape.get("builder", "car")) == "truck" or has_winch()):
		# Alarms, air brakes, hydraulics, the winch, hitching and straps.
		var wa := WorkAudio.new()
		wa.name = "WorkAudio"
		add_child(wa)
	if not _part_shapes.is_empty():
		# Moving parts change the shapes; keep the inertia from changing with them.
		var l := float(shape["length"])
		var w2 := float(shape["width"])
		var h := float(shape["height"]) * 0.7
		inertia = Vector3(h * h + l * l, w2 * w2 + l * l, w2 * w2 + h * h) * mass / 12.0


## Four-wheel drive, for a model with a transfer case ("transfer" in its
## drive: "low", the low range's ratio, and "part_time"). A part-time
## four-by-four (the old trucks) runs as rear-wheel drive in 2H, the front
## axle locked in as well in 4H (half the push at each end), and in 4L
## through the low range too: the same engine at the wheels times "low",
## for crawling through what 4H can't. One with full-time four-wheel drive
## runs on its "drivetrain" in 4A and has 4L. 4L goes in and out stopped
## (below LOW_SHIFT_KMH), as on the real ones; 2H and 4H on the move.
const LOW_SHIFT_KMH := 8.0
var drive_mode := ""
var _feather := 1.0 ## 4L's eased foot (0-1)


## The modes this vehicle has, the one it starts in first ([] for none).
func drive_modes() -> Array[String]:
	var t: Dictionary = spec.get("transfer", {})
	if t.is_empty() or shape.has("axles"):
		return []
	# Not a ternary: one of two literals comes back untyped, and
	# `var modes := drive_modes()` then fails (the wheel showed <NULL>).
	if bool(t.get("part_time", false)):
		return ["2H", "4H", "4L"]
	return ["4A", "4L"]


## The mode the next press goes to: round the list, past 4L while moving.
func next_drive_mode() -> String:
	var modes := drive_modes()
	if modes.is_empty():
		return ""
	var i := modes.find(drive_mode)
	var moving := absf(speed) * 3.6 >= LOW_SHIFT_KMH
	for k in modes.size():
		var m: String = modes[(i + 1 + k) % modes.size()]
		if moving and (m == "4L" or drive_mode == "4L"):
			continue
		return m
	return drive_mode


func set_drive_mode(mode: String) -> void:
	if not drive_modes().has(mode):
		return
	var t: Dictionary = spec["transfer"]
	if not t.has("_final"):
		t["_final"] = float(spec["gearbox"]["final"])
	drive_mode = mode
	# The share of the push at the front axle.
	var front := 0.5
	if mode == "2H":
		front = 0.0
	elif mode == "4A":
		front = _awd_front() if str(spec["drivetrain"]) == "awd" else (1.0 if str(spec["drivetrain"]) == "fwd" else 0.0)
	for i in _n:
		_drive_share[i] = 0.0 if _is_leg[i] else (front if _is_front[i] else 1.0 - front) * 0.5
	spec["gearbox"]["final"] = float(t["_final"]) * (float(t["low"]) if mode == "4L" else 1.0)
	_full_top_speed = -1.0
	# The native physics read the drive and gearing when bound: bind afresh.
	_native = null


## The axles from the model, or front and rear from its two axle positions.
func _axles() -> Array:
	if shape.has("axles"):
		return shape["axles"]
	var dt := str(spec["drivetrain"])
	return [
		{"z": float(shape["front_axle"]), "steer": 1.0, "drive": _awd_front() if dt == "awd" else (1.0 if dt == "fwd" else 0.0)},
		{"z": float(shape["rear_axle"]), "steer": 0.0, "drive": 1.0 - _awd_front() if dt == "awd" else (1.0 if dt == "rwd" else 0.0)},
	]


## An all-wheel-drive's share of the push at the front axle: "awd_front" in
## its drive, else 0.4 (a sporty, rear-biased system: the Imprezzo's centre
## diff, the Gadfly's). The crossovers built on a front-driver's floor send
## most of it to the front, as the real ones' couplings do.
func _awd_front() -> float:
	return float(spec.get("awd_front", 0.4))


func _axle_is_front(a: Dictionary) -> bool:
	if a.has("front"):
		return bool(a["front"])
	return float(a.get("steer", 0.0)) > 0.0 or bool(a.get("leg", false))


func _axle_drive(a: Dictionary) -> float:
	if a.has("drive"):
		return float(a["drive"])
	return 1.0 if bool(a.get("driven", false)) else 0.0


## How high the bottom of the body is at rest (m): the lowest of the
## lofted body between the axles and the collision boxes.
func _underside() -> float:
	var low := INF
	if shape.has("boxes"):
		for b: Dictionary in shape["boxes"]:
			var p: Array = b["pos"]
			var sz: Array = b["size"]
			if str(b.get("part", "")) == "":
				low = minf(low, float(p[1]) - float(sz[1]) * 0.5)
	else:
		low = float(shape["height"]) * 0.31
	if shape.has("stations"):
		var za := minf(float(shape.get("front_axle", -1.3)), float(shape.get("rear_axle", 1.3)))
		var zb := maxf(float(shape.get("front_axle", -1.3)), float(shape.get("rear_axle", 1.3)))
		for st: Array in shape["stations"]:
			if float(st[0]) >= za and float(st[0]) <= zb:
				low = minf(low, float(st[2]))
	return clampf(low, 0.1, 1.0) if low < INF else 0.3


## The body's collision: a box over the wheels, or the model's own boxes
## (a truck's cab, frame and deck). A box named as a part ("deck", "forks")
## moves with that part; one marked "deck" is a load floor.
func _build_collision() -> void:
	if not shape.has("boxes"):
		var height: float = shape["height"]
		var cs := CollisionShape3D.new()
		cs.shape = corner_cut_box(Vector3(float(shape["width"]) - 0.02, height * 0.62, float(shape["length"]) - 0.05), CORNER_CUT)
		cs.position.y = height * 0.62
		add_child(cs)
		return
	for b: Dictionary in shape["boxes"]:
		var box := BoxShape3D.new()
		var sz: Array = b["size"]
		box.size = Vector3(sz[0], sz[1], sz[2])
		var cs := CollisionShape3D.new()
		cs.shape = box
		var p: Array = b["pos"]
		cs.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(float(b.get("tilt", 0.0)))), Vector3(p[0], p[1], p[2]))
		add_child(cs)
		if bool(b.get("deck", false)):
			deck_shapes.append(cs)
		var part := str(b.get("part", ""))
		if part != "":
			if not _part_shapes.has(part):
				_part_shapes[part] = []
			(_part_shapes[part] as Array).append([cs, cs.transform])


## How far in (m, across and along) the four corners of a car's collision
## box are cut, the way the body is rounded at its corners: a pole or a
## wall met with a corner then pushes the car off sideways instead of
## catching the corner and slewing the car round it (tools/crash_feel.gd).
const CORNER_CUT := Vector2(0.28, 0.42)


## A box `size` with its four upright corner edges cut off `cut` (x
## across, y along), as a convex shape. (One each, not cached in a static:
## a physics shape still held by a static when the game quits is freed
## after the physics server, which corrupts memory on the way out.)
static func corner_cut_box(size: Vector3, cut: Vector2) -> ConvexPolygonShape3D:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var cx := minf(cut.x, hx * 0.45)
	var cz := minf(cut.y, hz * 0.3)
	var ring: Array[Vector2] = [
		Vector2(-hx + cx, -hz), Vector2(hx - cx, -hz), Vector2(hx, -hz + cz), Vector2(hx, hz - cz),
		Vector2(hx - cx, hz), Vector2(-hx + cx, hz), Vector2(-hx, hz - cz), Vector2(-hx, -hz + cz)]
	var pts := PackedVector3Array()
	for y: float in [-hy, hy]:
		for r in ring:
			pts.append(Vector3(r.x, y, r.y))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	return shape


## m: past this (the graphics setting's share of it: WorldLod), a plain car
## is drawn as its parked-car mesh in its paint, two draw calls, instead of
## its full model (thirteen even at its simplest). Every car the game
## simulates in full (the traffic round the player, and with other
## players, theirs) is one of these, so it adds up.
const DISTANT_FROM := 100.0


## The stand-in drawn past DISTANT_FROM: a one-car MultiMesh of the parked
## mesh (its paint goes in the custom data, as the far traffic's does), the
## visibility parent of everything else the car draws, so they hide as it
## shows (a hierarchical LOD). For plain cars with a parked mesh, and
## trucks, trailers and forklifts with their own (TruckBuilder._distant,
## its working parts at rest: _distant_follows_parts). A livery's words and
## a police or emergency vehicle's lights are worth the full model.
func _add_distant() -> void:
	if TrafficDensity.server or livery != "" or police != null or tool != null:
		return
	if _truck_distant != null:
		# A truck's own stand-in (TruckBuilder._distant): one draw call.
		var tmi := MeshInstance3D.new()
		tmi.name = "Distant"
		tmi.mesh = _truck_distant
		tmi.visibility_range_begin = DISTANT_FROM
		tmi.visibility_range_begin_margin = 4.0
		add_child(tmi)
		_distant = tmi
		_hang_under(self, tmi, "Distant")
		return
	var v := StreetProps.PARKED_MODELS.find(model_id)
	if v < 0 or v >= StreetProps._parked.size():
		return # not that kind, or no town's props made (a studio, a test)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = StreetProps._parked_mesh(v)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY) # a new instance's is all zeros
	mm.set_instance_custom_data(0, Color(paint.r, paint.g, paint.b, 1.0))
	var far := MultiMeshInstance3D.new()
	far.name = "Distant"
	far.multimesh = mm
	far.visibility_range_begin = DISTANT_FROM
	far.visibility_range_begin_margin = 4.0
	add_child(far)
	_distant = far
	_hang_under(self, far, "Distant")


## A truck's stand-in has its working parts at rest: while one is out (a
## rollback's deck tilted, a crane's boom up, a forklift's forks raised),
## the full model is drawn at any distance. The trailer's landing legs
## don't count: wound up or down, it's a few centimetres of leg at 100 m.
func _distant_follows_parts() -> void:
	if _distant == null:
		return
	var out := false
	for pname: String in _part_out:
		out = true
		break
	var begin := 1.0e9 if out else DISTANT_FROM
	if _distant.has_meta("lod_raw") and Vector2(_distant.get_meta("lod_raw")).x == begin:
		return
	if not _distant.has_meta("lod_raw") and is_equal_approx(_distant.visibility_range_begin, begin):
		return
	_distant.remove_meta("lod_raw")
	_distant.remove_meta("lod_set")
	_distant.visibility_range_begin = begin
	WorldLod.apply(_distant)


## Gives every mesh under `n` (but the lamps' glow, which may show alone
## at night) `far` as its visibility parent.
func _hang_under(n: Node, far: Node, path: String) -> void:
	for c in n.get_children():
		if c == far:
			continue
		var up := "../" + path
		if c is GeometryInstance3D and not str(c.name).begins_with("Lamps_"):
			(c as GeometryInstance3D).visibility_parent = NodePath(up)
		_hang_under(c, far, up)


## Built meshes, shared by every vehicle with the same look (ModelLod):
## key -> {"meshes": ..., "builder": CarBuilder (its kits let go) or null,
## "paint_surfaces": {"body": [surface, ...], "detail": [...]}}.
## A car's look is its model, livery and (for racing stripes) whether the
## paint is light or dark: the paint itself is a material on the paint
## surfaces of each car (_apply_paint), not a whole mesh per colour. A
## truck's paint is in its vertex colours, so a truck's look is its paint.
static var _mesh_cache := {}
var _paint_surfaces := {}
## The stand-in past DISTANT_FROM (_add_distant), a truck's own mesh for
## it, and the working parts that are out (not at rest) now.
var _distant: GeometryInstance3D
var _truck_distant: Mesh
var _part_out := {}


func _make_meshes() -> Dictionary:
	var key := warm_meshes(model_id, paint, livery, unit, shape)
	var entry: Dictionary = _mesh_cache[key]
	_builder = entry["builder"]
	_paint_surfaces = entry.get("paint_surfaces", {})
	return entry["meshes"]


## Puts this car's paint on the paint surfaces of a shared mesh ("body" or
## "detail"). The LODs are the same surfaces, so they get it too.
func _apply_paint(mi: MeshInstance3D, which: String) -> void:
	var surfaces: Array = _paint_surfaces.get(which, [])
	if surfaces.is_empty():
		return
	var mat := CarBuilder.paint_material(paint)
	for si: int in surfaces:
		mi.set_surface_override_material(si, mat)


## A car to look at and nothing more, for its picture (CarPhoto): the same
## meshes as the real one on the ground at 0, its paint on, no physics and
## not in Car.all. Trucks are their own stand-in, from further off.
static func photo_model(id: String, colour: Color) -> Node3D:
	var root := Node3D.new()
	var look := CarModels.shape_for(id)
	var entry: Dictionary = _mesh_cache[warm_meshes(id, colour)]
	var meshes: Dictionary = entry["meshes"]
	if meshes.get("distant") != null:
		var far := MeshInstance3D.new()
		far.mesh = meshes["distant"]
		root.add_child(far)
		return root
	for which: String in ["body", "detail"]:
		if meshes.get(which) == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[which]
		for si: int in (entry.get("paint_surfaces", {}) as Dictionary).get(which, []):
			mi.set_surface_override_material(si, CarBuilder.paint_material(colour))
		root.add_child(mi)
	var style: String = look.get("wheel_style", "alloy10")
	var r := float(look["wheel_radius"])
	for z: float in [float(look["front_axle"]), float(look["rear_axle"])]:
		for side: float in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = CarBuilder.wheel_mesh(r, float(look["wheel_width"]), style, false, 0.0)
			w.position = Vector3(float(look["track_half"]) * side, r, z)
			if CarBuilder.HANDMADE_WHEELS.has(style):
				w.rotation.y = PI if side < 0.0 else 0.0
			else:
				w.scale.x = side
			root.add_child(w)
	return root


## The cache key of a look (see _mesh_cache).
static func _look_key(model_id: String, paint: Color, livery: String, unit: int, shape: Dictionary) -> String:
	var tone := ""
	if str(shape.get("builder", "car")) == "truck":
		tone = paint.to_html()
	elif shape.get("stripes", false):
		# Racing stripes are light on a dark car and dark on a light one.
		tone = "light" if CarBuilder.light_stripes(paint) else "dark"
	return "%s|%s|%s|%d" % [model_id, tone, livery, unit]


## Builds (once) the meshes of a model's look, so the first car of that
## look to appear doesn't hold up a frame building them (35-90 ms each).
## Returns the cache key; `is_warm` says whether they're built already.
static func warm_meshes(model_id: String, paint: Color, livery := "", unit := 0, shape := {}) -> String:
	# A fleet's unit numbers are labels (PoliceGear: both sides and the
	# roof), not part of the mesh: every unit of a livery shares one, and a
	# new unit in a chase doesn't build a whole car mid-frame.
	var prefix := _unit_prefix(livery)
	if prefix != "":
		unit = 0
	if shape.is_empty():
		shape = CarModels.shape_for(model_id, livery, unit)
	var key := _look_key(model_id, paint, livery, unit, shape)
	if not _mesh_cache.has(key):
		if TrafficDensity.server:
			# A dedicated server draws nothing: no meshes, only the builder's
			# answers from the shape (where the steering wheel and the
			# police band are).
			var nb: CarBuilder = null if str(shape.get("builder", "car")) == "truck" else CarBuilder.new(shape, paint)
			_mesh_cache[key] = {"meshes": {"body": null}, "builder": nb}
		elif str(shape.get("builder", "car")) == "truck":
			_mesh_cache[key] = {"meshes": TruckBuilder.new(shape, paint).build(), "builder": null}
		else:
			var b := CarBuilder.new(shape, paint)
			var body := b.make_body()
			var glow := {}
			for kind: String in LampGlow.KINDS:
				var m := LampGlow.build(b.lamps, kind)
				if m != null:
					glow[kind] = m
			b.release_kits()
			# Which surfaces are paint, for each car's own colour on them.
			var pm := CarBuilder.paint_material(paint)
			var surfaces := {}
			for k: String in ["body", "detail"]:
				var mesh: Mesh = body if k == "body" else b.detail_mesh
				var list: Array[int] = []
				for si in mesh.get_surface_count():
					if mesh.surface_get_material(si) == pm:
						list.append(si)
				surfaces[k] = list
			_mesh_cache[key] = {"meshes": {"body": body, "detail": b.detail_mesh, "lamps": glow, "plate": LicencePlate.mesh(b.plates)}, "builder": b, "paint_surfaces": surfaces}
	return key


static func is_warm(model_id: String, paint: Color, livery := "", unit := 0) -> bool:
	if _unit_prefix(livery) != "":
		unit = 0
	return _mesh_cache.has(_look_key(model_id, paint, livery, unit, CarModels.shape_for(model_id, livery, unit)))


## The fleet letters a livery puts on its plates ("" for none).
static func _unit_prefix(livery: String) -> String:
	if livery == "" or not CarModels.LIVERIES.has(livery):
		return ""
	return str((CarModels.LIVERIES[livery] as Dictionary).get("shape", {}).get("unit_prefix", ""))


func _part_pivot(pname: String) -> Node3D:
	if not _part_pivots.has(pname):
		var n := Node3D.new()
		n.name = "Part_" + pname
		_body.add_child(n)
		_part_pivots[pname] = n
	return _part_pivots[pname]


## Move a working part (its meshes and collision) to where it is now, as a
## transform from its rest position, in the vehicle's frame.
func set_part_transform(pname: String, xform: Transform3D) -> void:
	if _part_pivots.has(pname):
		(_part_pivots[pname] as Node3D).transform = xform
	if _distant != null and not pname.begins_with("leg"):
		var was := _part_out.has(pname)
		var now := not xform.is_equal_approx(Transform3D.IDENTITY)
		if now != was:
			if now:
				_part_out[pname] = true
			else:
				_part_out.erase(pname)
			_distant_follows_parts()
	var shapes: Array = _part_shapes.get(pname, [])
	for entry: Array in shapes:
		(entry[0] as CollisionShape3D).transform = xform * (entry[1] as Transform3D)
	if not shapes.is_empty():
		# A part moving its collision (legs down, a deck tilting) wakes the
		# body: asleep, Jolt wouldn't push it off what the part now meets.
		sleeping = false


## Start held still (somewhere the town hasn't been built yet): it stays
## put until the camera comes near and there's ground under it.
func start_parked() -> void:
	freeze = true
	_parked_time = 2.0


## Dropping because the street under it has been taken away (the player's
## just been moved across town, before it was held still as parked), not off
## something: there's nothing down there but the safety floor.
func _street_gone() -> bool:
	if wheels_down > 0 or linear_velocity.y > -0.3:
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 2.0, global_position + Vector3.DOWN * 60.0, Layers.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or str((hit["collider"] as Node).name) == "SafetyFloor"


## Let go again after that: if it had sunk before it was held, back up onto
## the street, or its wheels would be under it and it'd sit on its belly.
func _out_of_the_road() -> void:
	if global_basis.y.y < 0.7:
		return
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.5, global_position, Layers.GROUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["position"] as Vector3).y < global_position.y + 0.2 or str((hit["collider"] as Node).name) == "SafetyFloor":
		return
	global_position.y = (hit["position"] as Vector3).y + 0.1
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


## True if the real ground is built within a few metres below a body, so
## it's safe to let it fall. The coarse safety floor a metre under the
## ground (Terrain.build_global) doesn't count: landing on it and then
## having the street appear above would drop the body a metre.
static func ground_below(body: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * 2.0, body.global_position + Vector3.DOWN * 3.0, Layers.GROUND)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and str((hit["collider"] as Node).name) != "SafetyFloor"


## Where the steering wheel sits (in the vehicle's space): from the car's
## own body, or for a truck the same rule from its seat ("wheel_rise",
## "wheel_reach", "column_degrees").
func _steering_transform() -> Transform3D:
	if str(shape.get("builder", "car")) != "truck":
		return _builder.steering_transform()
	var sp: Array = shape["seat"]
	var c := Vector3(float(sp[0]), float(sp[1]) + float(shape.get("wheel_rise", 0.36)), float(sp[2]) - float(shape.get("wheel_reach", 0.42)))
	return Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(float(shape.get("column_degrees", 24.0)))), c)


## Where the driver's hands hold the steering wheel (0 left, 1 right) and
## the wheel's hub, in the vehicle's own space. They turn with the wheel.
func steering_grips() -> Array[Vector3]:
	if steering_wheel == null:
		return []
	var xf := steering_wheel.transform
	return [xf * CarBuilder.steering_grip(0, _steer_radius), xf * CarBuilder.steering_grip(1, _steer_radius), xf.origin]


## The speedometer reads what the HUD's does (main.gd's SPEEDO_SCALE).
const SPEEDO_SCALE := 1.0
var _needles: Array = [] ## [MeshInstance3D, "speed" or "rpm", top, value shown]


## The dash's needles, for the car you're looking out of (CameraRig, in the
## driver's seat): the speedometer and the rev counter, moving as a real
## needle does, quick but not jumpy, and sweeping up from nothing as you
## take the seat. Only for a car with dials (CarBuilder.gauges); made the
## first time they're looked at, two small parts on the body.
func show_gauges(delta: float) -> void:
	if _builder == null or _builder.gauges.is_empty() or TrafficDensity.server:
		return
	if _needles.is_empty():
		for g: Array in _builder.gauges:
			var mi := MeshInstance3D.new()
			mi.mesh = CarBuilder.needle_mesh(float(g[1]))
			mi.position = g[0]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ModelLod.near_only(mi)
			_body.add_child(mi)
			_needles.append([mi, str(g[2]), float(g[3]), 0.0])
	for n: Array in _needles:
		var want := 0.0
		if str(n[1]) == "speed":
			want = absf(speed) * 3.6 * SPEEDO_SCALE
		elif not stalled and _has_engine:
			want = shown_rpm
		var shown := float(n[3])
		shown = lerpf(shown, want, 1.0 - exp(-delta * 9.0))
		n[3] = shown
		(n[0] as MeshInstance3D).basis = Basis(Vector3.BACK, CarBuilder._gauge_angle(shown / float(n[2])))


## The light that comes in through the glass, for the car you're looking
## out of: without bounced light (only High has any, and that only on the
## screen) the inside of a car is lit by the sun alone, and from the seat
## the pillars, the roof and the dash read as nearly black. A soft fill
## under the roof, no shadows, reaching no further than the cabin
## (CameraRig turns it on in the driver's seat, off out of it).
const CABIN_FILL := 0.3
const CABIN_FILL_COLOUR := Color(1.0, 0.97, 0.92)
var _cabin_light: OmniLight3D


func cabin_fill(on: bool) -> void:
	if TrafficDensity.server or _body == null or not shape.has("cabin"):
		return
	if on and _cabin_light == null:
		var cab: Dictionary = shape["cabin"]
		var l := OmniLight3D.new()
		l.name = "CabinFill"
		l.light_color = CABIN_FILL_COLOUR
		l.light_energy = CABIN_FILL
		l.light_specular = 0.15
		l.shadow_enabled = false
		l.omni_range = clampf(float(shape["width"]) * 0.95, 1.4, 2.2)
		l.omni_attenuation = 0.8
		var sp: Array = shape["seat"]
		l.position = Vector3(0.0, float(cab["roof"]) - 0.12, float(sp[2]) - 0.15)
		_body.add_child(l)
		_cabin_light = l
	if _cabin_light != null:
		_cabin_light.visible = on
	_seat_glass(on)


## The glass seen from the seat: clear (CarBuilder "glass_inside") while
## you're in it, the shared tinted glass again when you're not.
func _seat_glass(on: bool) -> void:
	var outside := CarBuilder.material("glass")
	var inside := CarBuilder.material("glass_inside") if on else null
	for n: Node in _body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(si) == outside:
				mi.set_surface_override_material(si, inside)


## Where the driver's eyes are at rest, in the vehicle's own space: over
## the seated driver's head's pivot (about 0.64 m over the hips and 5 cm
## behind them), a little behind where the eyes really are, as driving
## games set it: a screen shows about half what two eyes take in, and
## from the eyes themselves the A pillar is a slab and the dials drop out
## of sight under the wheel. Clear of the roof by a head's worth, so the
## header isn't in the eye line. A shape can say exactly ("eye"). The
## player's seat setting moves it from here (SeatSettings).
const EYE_RISE := 0.72
const EYE_BACK := 0.06
const EYE_UNDER_ROOF := 0.2
const EYE_MIN_RISE := 0.7
func eye_point() -> Vector3:
	var sp: Array = shape["seat"]
	if shape.has("eye"):
		var e: Array = shape["eye"]
		return Vector3(float(e[0]), float(e[1]), float(e[2]))
	var y := float(sp[1]) + EYE_RISE
	var cab: Dictionary = shape.get("cabin", {})
	if cab.has("roof"):
		# (Never lower than EYE_MIN_RISE: below it the eyes are in the
		# driver's own neck, which is drawn; a low car's roof is just close.)
		y = clampf(float(cab["roof"]) - EYE_UNDER_ROOF, float(sp[1]) + EYE_MIN_RISE, y)
	return Vector3(float(sp[0]), y, float(sp[2]) + EYE_BACK)


## Where the driver's feet rest (left on the floor, right on the pedal), in
## the vehicle's own space.
func pedal_points() -> Array[Vector3]:
	var sp: Array = shape["seat"]
	var hip := Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
	var floor_y := hip.y - 0.45 # a truck's cab floor, below the seat
	if shape.has("stations"):
		floor_y = float(shape["stations"][0][2])
		for st: Array in shape["stations"]:
			if float(st[0]) > hip.z:
				break
			floor_y = float(st[2])
	floor_y += 0.03
	var drop := hip.y - (floor_y + 0.09)
	var reach := sqrt(maxf(0.0, 0.76 * 0.76 - drop * drop))
	return [Vector3(hip.x - 0.1, floor_y + 0.09, hip.z - reach * 0.95), Vector3(hip.x + 0.11, floor_y + 0.11, hip.z - reach)]


## The throttle the engine is getting, -1 (reversing) to 1.
func throttle_input() -> float:
	return _throttle


## Another player's car (net_puppet): what its driver's game says the
## engine, pedals and steering are doing, for the sounds, lamps and wheels.
func net_show(revs: float, in_gear: int, throttle: float, brake: float, steer: float, slide: float, limiter: bool) -> void:
	rpm = revs
	shown_rpm = revs
	gear = in_gear
	_throttle = throttle
	brake_applied = brake
	steer_angle = steer
	skid = slide
	_limiting = limiter


## True for the moment the gearbox is between gears.
func is_shifting() -> bool:
	return _shift_timer > 0.0 and gear > 0


## True while the engine is bouncing off its rev limiter: the throttle down
## and the revs at the redline, so the fuel's cut (the HUD's rev strip and
## CarAudio's stutter both say so).
func at_limiter() -> bool:
	return _limiting


## The revs to change up at from gear `g` (1 is first): the first revs where
## the next gear pushes the car as hard as this one, from this engine's own
## torque curve (the automatic's rule), and no higher than just under the
## redline. 0 in top gear. Worked out once per gear.
func shift_rpm(g: int) -> float:
	if spec.get("engine") == null:
		return 0.0
	var ratios: Array = spec["gearbox"]["ratios"]
	if g < 1 or g >= ratios.size():
		return 0.0
	if _shift_rpms.is_empty():
		var redline := float(spec["engine"]["redline_rpm"])
		for i in ratios.size() - 1:
			var step := float(ratios[i + 1]) / float(ratios[i])
			var at := redline * SHIFT_WINDOW_MAX
			var r := redline * 0.5
			while r < redline:
				if _torque_at(r * step) * float(ratios[i + 1]) >= _torque_at(r) * float(ratios[i]):
					at = minf(r, at)
					break
				r += 25.0
			_shift_rpms.append(at)
	return float(_shift_rpms[g - 1])


## True if the player `player_id` may get in: the car is theirs or
## nobody's, and no one else is at the wheel.
func can_enter(player_id: String) -> bool:
	return (owner_id == "" or owner_id == player_id) and driver == null


## Where the driver's door is, for getting in (world space).
func door_point() -> Vector3:
	return door_stand(-1.0, 0.15)


## Where to stand by a front door (side -1 the driver's, 1 the
## passenger's), `out` m from the side, on the ground (world space): just
## behind the door where it opens (Car.set_door), clear of its swing, and
## beside the seat where it doesn't.
func door_stand(side: float, out := 0.45) -> Vector3:
	var z := float(shape["seat"][2])
	var d: Dictionary = _builder.doors.get(-1 if side < 0.0 else 1, {}) if _builder != null else {}
	if not d.is_empty():
		z = maxf(z, float(d["z1"]) + 0.28)
	return global_transform * Vector3(signf(side) * (float(shape["width"]) * 0.5 + out), 0.0, z)


# --- doors that open ----------------------------------------------------------------------------

## How far round a door swings, fully open (radians).
const DOOR_OPEN := 1.15
var _detail_mi: MeshInstance3D
var _door_skel: Skeleton3D
var _door_amount := {-1: 0.0, 1: 0.0}
## Labels (PoliceGear's words) on a door, which swing with it: node ->
## [side, its transform shut].
var _door_labels := {}


## Where a front door's handle is now, as it swings (world; side -1 the
## driver's): the pull outside, just ahead of the door's back edge under
## the window, or (`inside`) the pull on the door card. INF if the doors
## don't open.
func door_handle(side: float, inside := false) -> Vector3:
	if not has_doors():
		return Vector3.INF
	var s := -1 if side < 0.0 else 1
	var d: Dictionary = _builder.doors[s]
	var hinge: Vector3 = d["hinge"]
	var y := float(shape["cabin"]["belt"]) - 0.085
	var p := Vector3(hinge.x + float(s) * 0.03, y, float(d["z1"]) - 0.15)
	if inside:
		p = Vector3(hinge.x - float(s) * 0.1, y - 0.06, float(d["z1"]) - 0.3)
	var a := DOOR_OPEN * (1.0 - pow(1.0 - float(_door_amount[s]), 2.0))
	var turn := Basis(Vector3.UP, float(s) * a)
	return _body.global_transform * (hinge + turn * (p - hinge))


## Can this car's front doors open (a car built with them split out)?
func has_doors() -> bool:
	return _builder != null and not _builder.doors.is_empty() and body_mesh != null


## Opens the front door on `side` (-1 the driver's, 1 the passenger's) to
## `amount` (0 shut .. 1 open). The body and interior meshes get a little
## skeleton (the body and a bone for each door, on its hinge) only while a
## door's open, so a shut car draws exactly as it always has.
func set_door(side: float, amount: float) -> void:
	if not has_doors():
		return
	var s := -1 if side < 0.0 else 1
	amount = clampf(amount, 0.0, 1.0)
	if is_equal_approx(_door_amount[s], amount):
		return
	_door_amount[s] = amount
	var open := float(_door_amount[-1]) > 0.0005 or float(_door_amount[1]) > 0.0005
	if open and _door_skel == null:
		_door_rig()
	if _door_skel == null:
		return
	# Swung out round the hinge: a quick start, slowing to a stop at the
	# check strap.
	var a := DOOR_OPEN * (1.0 - pow(1.0 - amount, 2.0))
	var bone: int = _builder.doors[s]["bone"]
	var turn := Basis(Vector3.UP, float(s) * a)
	_door_skel.set_bone_pose_rotation(bone, turn.get_rotation_quaternion())
	var hinge: Vector3 = _builder.doors[s]["hinge"]
	for l: Node3D in _door_labels:
		if not is_instance_valid(l):
			continue
		var e: Array = _door_labels[l]
		if int(e[0]) == s:
			var shut: Transform3D = e[1]
			l.transform = Transform3D(turn, hinge - turn * hinge) * shut
	if not open:
		_door_unrig()


## The skeleton the doors swing on, and the meshes put on it.
func _door_rig() -> void:
	var sk := Skeleton3D.new()
	sk.name = "Doors"
	sk.add_bone("body")
	var skin := Skin.new()
	skin.add_bind(0, Transform3D.IDENTITY)
	for s: int in [-1, 1]:
		var d: Dictionary = _builder.doors[s]
		var i := sk.add_bone("door_l" if s < 0 else "door_r")
		sk.set_bone_parent(i, 0)
		var rest := Transform3D(Basis.IDENTITY, d["hinge"])
		sk.set_bone_rest(i, rest)
		sk.reset_bone_pose(i)
		skin.add_bind(i, rest.affine_inverse())
	_body.add_child(sk)
	_door_skel = sk
	for mi: MeshInstance3D in [body_mesh, _detail_mi]:
		if mi != null:
			mi.skin = skin
			mi.skeleton = mi.get_path_to(sk)
	# Words laid on a door (the police's) go with it.
	_door_labels.clear()
	for l: Node in find_children("*", "Label3D", true, false):
		var l3 := l as Label3D
		var p := _body.global_transform.affine_inverse() * l3.global_position
		for s: int in [-1, 1]:
			var d: Dictionary = _builder.doors[s]
			if signf(p.x) == float(s) and p.z > float(d["z0"]) and p.z < float(d["z1"]) and absf(p.x) > float(shape["width"]) * 0.3:
				# Kept in the body's space, so it can swing round the hinge.
				l3.reparent(_body, true)
				_door_labels[l3] = [s, l3.transform]


func _door_unrig() -> void:
	for mi: MeshInstance3D in [body_mesh, _detail_mi]:
		if mi != null:
			mi.skeleton = NodePath()
			mi.skin = null
	for l: Node3D in _door_labels:
		if is_instance_valid(l):
			l.transform = (_door_labels[l] as Array)[1]
	_door_labels.clear()
	_door_skel.queue_free()
	_door_skel = null


## A clear spot beside the car to step out to, driver's side first.
func exit_transform() -> Transform3D:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.6
	q.shape = capsule
	q.collision_mask = Layers.SOLID | Layers.VEHICLES | Layers.BOUNDARY | Layers.CARGO
	var ex: Array[RID] = [get_rid()]
	q.exclude = ex
	var sx := float(shape["width"]) * 0.5 + 0.5
	# Behind the door, clear of its swing (door_stand), or beside the seat.
	var sz := (global_transform.affine_inverse() * door_stand(-1.0)).z
	var ez := float(shape["length"]) * 0.5 + 0.9
	var yaw := global_basis.get_euler().y
	for local: Vector3 in [Vector3(-sx, 0, sz), Vector3(sx, 0, sz), Vector3(-sx, 0, sz + 1.3), Vector3(sx, 0, sz + 1.3), Vector3(0, 0, -ez), Vector3(0, 0, ez)]:
		var p := global_transform * local
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.0)
		if space.intersect_shape(q, 1).is_empty():
			return Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * 0.3)
	return Transform3D(Basis(Vector3.UP, yaw), global_transform * Vector3(-sx, 0, sz) + Vector3.UP * 2.0)


## A point on the vehicle from the model (e.g. "hitch", "kingpin", "tow_front"),
## in world space, or null if it has none.
func model_point(key: String) -> Variant:
	var d: Variant = shape.get(key)
	if d is Dictionary:
		var p: Array = (d as Dictionary)["pos"]
		return global_transform * Vector3(p[0], p[1], p[2])
	return null


## The bump stop: much stiffer than the spring, but never stiffer than one
## physics step can follow without bouncing.
func _bump_for(i: int) -> float:
	return minf(_k_design[i] * 8.0, _corner_mass[i] * pow(1.2 * Engine.physics_ticks_per_second, 2.0))


## The physics now runs a different number of steps a second (Graphics, at
## the 30 fps cap): the springs as designed again, fitted to the new step
## on the next one (_limit_springs).
func physics_rate_changed() -> void:
	for i in mini(_n, _k_design.size()):
		_k_of[i] = _k_design[i]
		_c_of[i] = _c_design[i]
		_bump_k[i] = _bump_for(i)
		_grip_m[i] = _wheel_mass
	_limited = false


## Springs sized for a full payload can be too much for the empty body: a
## light, narrow trailer would over-correct every physics step and shake
## itself round. So each wheel's spring, damper and bump stop are kept to
## what the body itself (its mass and inertia as felt at that wheel) can
## follow in one step. Far below these limits for a car, so cars are
## unchanged. Done on the first physics step, when the engine knows the
## body's inertia, and again when the step changes (physics_rate_changed).
func _limit_springs(delta: float) -> void:
	var state := PhysicsServer3D.body_get_direct_state(get_rid())
	var inv_i: Basis = state.inverse_inertia_tensor
	if state.inverse_mass <= 0.0 or inv_i.x.length_squared() == 0.0:
		# Just woken from being held still: the engine still has it as an
		# immovable body. Wait a step for its real mass and inertia.
		return
	_limited = true
	var com := global_transform * center_of_mass
	var up := global_basis.y
	for i in _n:
		var r := global_transform * _mounts[i] - com
		var arm := r.cross(up)
		var m_eff := 1.0 / (1.0 / mass + arm.dot(inv_i * arm))
		_c_of[i] = minf(_c_of[i], 0.3 * m_eff / delta)
		_k_of[i] = minf(_k_of[i], 0.15 * m_eff / (delta * delta))
		_bump_k[i] = minf(_bump_k[i], 0.6 * m_eff / (delta * delta))
		# The same along the ground: grip pushes at the road, well below the
		# weight, so it rocks the body as well as moving it.
		var worst := 0.0
		for dir: Vector3 in [global_basis.x, global_basis.z]:
			var a := r.cross(dir)
			worst = maxf(worst, a.dot(inv_i * a))
		_grip_m[i] = minf(_wheel_mass, 1.0 / (1.0 / mass + worst))
	if _native != null:
		_native.call("refresh_springs")


## The hitch key while driving: couple or uncouple a trailer, or hook the
## winch. Returns a line for the HUD ("" if there's nothing to do).
func hitch_action() -> String:
	if tool != null:
		var msg := tool.hitch_action()
		if msg != "":
			return msg
	if not shape.has("hitch"):
		return line_action()
	if towing != null:
		if absf(speed) > 1.0:
			return "Stop before uncoupling"
		var t := towing
		Coupling.uncouple(self)
		return "Uncoupled the %s" % t.display_name()
	if Coupling.try_couple(self):
		return "Coupled the %s" % towing.display_name()
	var n := Coupling.nearest(self)
	if n.is_empty():
		return "No trailer here: back the fifth wheel under a trailer's nose"
	return "Back up %.1f m more under the %s" % [float(n["gap"]), (n["trailer"] as Car).display_name()]


## The strap you carry: every vehicle has one; with Maple Tire's recovery
## strap it reaches further.
static func strap_length() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var gs := tree.root.get_node_or_null("GameState") if tree != null else null
	return LONG_STRAP_LENGTH if gs != null and int(gs.call("item_count", "recovery_strap")) > 0 else STRAP_LENGTH


## The grip wheel `i`'s ground allows (GroundMap "grip"), with all-terrain
## or mud tyres ("tyres.offroad", CarParts) winning back that share of what
## soft ground takes away.
func _ground_grip(i: int) -> float:
	var gk: Dictionary = GroundMap.KINDS[_kind[i]]
	var g := float(gk["grip"])
	return g + (1.0 - g) * float(spec["tyres"].get("offroad", 0.0)) * float(gk["soft"])


## True if this vehicle has a winch on the front.
func has_winch() -> bool:
	return bool(shape.get("winch", false))


## The winch line that's hooked on now (the tow truck's or the front
## winch's), or null, for the winch's sound.
func winch_line() -> TowLine:
	if tool is RollbackTool:
		return (tool as RollbackTool).line
	if tool is CraneTool:
		return (tool as CraneTool).line
	if tow_line != null and tow_line.reel_speed > 0.0:
		return tow_line
	return null


## Where a strap or cable can go on a body (its own frame): a vehicle's
## front and back tow eyes, a load's front and back.
static func tow_points(b: RigidBody3D) -> Array[Vector3]:
	if b is Car:
		var half := float((b as Car).shape["length"]) * 0.5
		return [Vector3(0.0, 0.4, -half + 0.1), Vector3(0.0, 0.4, half - 0.1)]
	if b is Cargo:
		var s := (b as Cargo).size
		return [Vector3(0.0, 0.15, -s.z * 0.5), Vector3(0.0, 0.15, s.z * 0.5)]
	return [Vector3.ZERO]


## The hitch key in an ordinary vehicle: put the tow strap (or the winch
## cable) on the nearest vehicle, or the winch on a tree or post ahead, or
## take it off again. Returns a line for the HUD.
func line_action() -> String:
	if tow_line != null:
		var what := tow_line.other_name()
		_drop_line()
		return "Unhooked from the %s" % what
	# Someone else's line on this one: take it off.
	for n in get_tree().get_nodes_in_group("vehicles"):
		var v := n as Car
		if v != null and v.tow_line != null and v.tow_line.other == self:
			var who := v.display_name()
			v._drop_line()
			return "Unhooked the %s's line" % who
	var strap := strap_length()
	var mine := tow_points(self)
	var best: RigidBody3D = null
	var best_mine := 0
	var best_at := Vector3.ZERO
	var best_d := strap
	for n in get_tree().get_nodes_in_group("vehicles") + get_tree().get_nodes_in_group("cargo"):
		var b := n as RigidBody3D
		if b == null or b == self or b.freeze or b == towed_by or b == towing:
			continue
		for k in mine.size():
			var here := global_transform * mine[k]
			# The winch reaches further, off the front.
			var reach := WINCH_REACH if k == 0 and has_winch() else strap
			for local: Vector3 in tow_points(b):
				var at := b.global_transform * local
				var d := here.distance_to(at)
				if d < minf(reach, best_d if best != null else reach):
					best = b
					best_mine = k
					best_at = at
					best_d = d
	if best != null:
		var winch := best_mine == 0 and has_winch()
		tow_line = TowLine.make(self, mine[best_mine], best, best_at, not winch)
		var what := tow_line.other_name()
		if best is Car and (best as Car).driver == null:
			# Out of gear with the brakes off, so it can be pulled.
			(best as Car).free_rolling = true
		if winch:
			_set_winch(tow_line)
			return "Winch hooked to the %s: wind it in" % what
		tow_line.make_strap(maxf(tow_line.length, strap))
		return "Strap on the %s: take up the slack, then pull. A run at it snatches it out" % what
	if has_winch():
		var anchor := _winch_anchor()
		if not anchor.is_empty():
			tow_line = TowLine.make(self, mine[0], anchor["body"], anchor["at"])
			_set_winch(tow_line)
			return "Winch on the %s: wind it in" % tow_line.other_name()
		return "Nothing to hook: a vehicle within %d m, or a tree or post ahead within %d m" % [int(strap), int(WINCH_REACH)]
	return "Nothing to strap to: get within %d m of another vehicle" % int(strap)


func _set_winch(l: TowLine) -> void:
	l.max_force = WINCH_FORCE
	l.reel_speed = WINCH_SPEED
	l.payout_speed = 0.8


## Something solid ahead for the winch: the nearest tree trunk, pole,
## post or wall in a fan in front, within reach.
func _winch_anchor() -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := global_transform * (tow_points(self)[0] + Vector3(0.0, 0.3, 0.0))
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.SOLID
	q.exclude = coupled_rids()
	var best := {}
	var best_d := WINCH_REACH
	var fwd := -global_basis.z
	for k in 15:
		var dir := fwd.rotated(Vector3.UP, deg_to_rad(-56.0 + k * 8.0))
		q.from = from
		q.to = from + dir * WINCH_REACH
		var h := space.intersect_ray(q)
		if h.is_empty() or h["collider"] is RigidBody3D:
			continue
		var d := from.distance_to(h["position"])
		if d < best_d:
			best_d = d
			var body := h["collider"] as CollisionObject3D
			if not body.has_meta("anchor_name"):
				body.set_meta("anchor_name", _anchor_name(body))
			best = {"body": body, "at": h["position"]}
	return best


static func _anchor_name(body: Node) -> String:
	var n := String(body.name)
	if n.begins_with("TreeTrunks") or n.contains("Tree"):
		return "tree"
	if n.begins_with("Building"):
		return "building"
	if n.contains("Fence"):
		return "fence"
	if n.contains("Hydrant"):
		return "hydrant"
	if n.contains("Signal") or n.contains("Pole") or n.contains("Light"):
		return "pole"
	return "post"


func _drop_line() -> void:
	if tow_line == null:
		return
	if is_instance_valid(tow_line.other) and tow_line.other is Car:
		var c := tow_line.other as Car
		if c.driver == null:
			c.free_rolling = false
	tow_line.queue_free()
	tow_line = null


## The bodies this one is joined to (hitched), which its wheels and straps ignore.
## (The same array each time until what's hitched changes: don't change it.)
func coupled_rids() -> Array[RID]:
	var a := towed_by.get_instance_id() if towed_by != null else 0
	var b := towing.get_instance_id() if towing != null else 0
	if a != _coupled_by or b != _coupled_to or _passing_changed:
		_passing_changed = false
		_coupled_by = a
		_coupled_to = b
		var out: Array[RID] = [get_rid()]
		if towed_by != null:
			out.append(towed_by.get_rid())
		if towing != null:
			out.append(towing.get_rid())
		out.append_array(_passing)
		_coupled_rids = out
	return _coupled_rids


## Cars this one's in the same space as for now (another player's, online:
## OnlineRemote): bodies and wheels ignore them till they're apart.
var _passing: Array[RID] = []
var _passing_changed := false


func pass_through(other: Car, on: bool) -> void:
	if on:
		add_collision_exception_with(other)
		_passing.append(other.get_rid())
	else:
		remove_collision_exception_with(other)
		_passing.erase(other.get_rid())
	_passing_changed = true


## How near to tipping over: the worst of this vehicle's and its trailer's
## load transfer, 0 sitting level to 1 with the inside wheels carrying
## nothing (on their way up). Kept while someone drives a truck, for the
## warnings: the pad (DriveRumble), the HUD and the creak (WorkAudio).
var tipping := 0.0
## Where a truck's inside wheels start to lift (sideways g), and when it's
## next worked out again (lift_g).
var _lift_g := INF
var _lift_check := 0.0
## What lift_g works out from a unit's track and the height of its weight
## and its load's (calibrated on the test pad: a flatbed of bricks lifts its
## inside wheels at 0.33 g, a third under a rigid box on its track, as the
## springs and tyres let it lean out over them; tools/truck_test.gd "tip").
const LIFT_FROM_STATIC := 0.63


## This unit's load transfer across its wheels (0 level, 1 the inside
## wheels unloaded); 0 in the air.
func lean_ratio() -> float:
	var l := 0.0
	var r := 0.0
	for i in _n:
		if _is_leg[i] or _hits[i] == null:
			continue
		if _mounts[i].x < 0.0:
			l += _loads[i]
		else:
			r += _loads[i]
	if l + r < 1.0:
		return 0.0
	return absf(l - r) / (l + r)


## The sideways g where this truck's (or its trailer's) inside wheels start
## to come up, from its weight and what's on its deck (INF for a car: its
## tyres let go long before). Refreshed twice a second while it's driven.
func lift_g() -> float:
	return _lift_g


func _watch_tipping(delta: float) -> void:
	if driver == null or str(shape.get("builder", "")) != "truck":
		tipping = 0.0
		return
	tipping = lean_ratio()
	if towing != null:
		tipping = maxf(tipping, towing.lean_ratio())
	_lift_check -= delta
	if _lift_check > 0.0:
		return
	_lift_check = 0.5
	_lift_g = _unit_lift_g()
	if towing != null:
		_lift_g = minf(_lift_g, towing._unit_lift_g())


## One unit's: its own weight at its cg_height and each load on its deck at
## its own, over its narrowest track. Only with something on its deck: an
## empty truck's springs and tyres hold it far better than the box worked
## out here (a tractor alone corners at 0.67 g with its wheels down), and
## it slides first.
func _unit_lift_g() -> float:
	var track := INF
	for i in _n:
		if not _is_leg[i]:
			track = minf(track, absf(_mounts[i].x))
	if track == INF:
		return INF
	var up := global_basis.y
	var base := global_position
	var m := mass
	var mh := mass * float(spec["body"].get("cg_height", 0.6))
	if deck_shapes.is_empty():
		return INF
	var loads := tie_downs.loads_on_deck()
	if loads.is_empty():
		return INF
	for l in loads:
		var b: RigidBody3D = l["body"]
		var com := b.global_transform * (b.center_of_mass if b.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM else Vector3.ZERO)
		m += b.mass
		mh += b.mass * maxf(0.0, (com - base).dot(up))
	return LIFT_FROM_STATIC * track / maxf(0.3, mh / m)


func _physics_process(delta: float) -> void:
	if TickProfile.on:
		var u := Time.get_ticks_usec()
		_physics_step(delta)
		TickProfile.add(&"cars (Car._physics_process)", Time.get_ticks_usec() - u)
	else:
		_physics_step(delta)


func _physics_step(delta: float) -> void:
	_age += delta
	if rail:
		_rail_step(delta)
		return
	_read_controls(delta)
	# Parked, still and well away from the camera: hold it fixed, so it can't
	# drop through a street that's being dropped or rebuilt round it. Parked
	# cars near the player stay real, so they can be bumped and shoved.
	if _rest_step(delta):
		return
	if driver == null and linear_velocity.length() < 0.3:
		_parked_time += delta
	else:
		_parked_time = 0.0
	var far := camera_position(self).distance_squared_to(global_position) > 150.0 * 150.0
	var want_freeze := driver == null and ai_controls == null and far and (_parked_time > 1.5 or _street_gone()) and (towed_by == null or towed_by.freeze)
	if want_freeze and not freeze:
		freeze = true
	elif freeze and not want_freeze and (driver != null or ground_below(self)):
		# Only let go once the street under it has been built.
		freeze = false
		_out_of_the_road()
	if freeze and driver == null and ai_controls == null and tool == null and tow_line == null and towing == null and towed_by == null:
		# Held still, parked far off: nothing to move, turn or light (most of
		# the town's real parked cars, every step).
		speed = 0.0
		plane_velocity = Vector2.ZERO
		yaw_rate = 0.0
		skid = 0.0
		_last_velocity = Vector3.ZERO
		return
	if tool != null:
		tool.physics(delta)
	if tow_line != null:
		if not tow_line.valid():
			var snapped := tow_line.broken
			_drop_line()
			if snapped:
				_jolt_camera(0.5)
				line_snapped.emit()
		else:
			tow_line.lever = 0.0
			if driver != null and tow_line.reel_speed > 0.0 and not GamePause.held():
				tow_line.lever = Input.get_action_strength("aux_in") - Input.get_action_strength("aux_out")
			elif driver == null:
				tow_line.lever = WinchHand.lever_for(self) # on the remote
			var before := tow_line.tension
			tow_line.physics(delta)
			# Snatched tight: you feel it (the camera, the pad, a creak).
			var rise := (tow_line.tension - before) / delta
			if rise > LINE_YANK and tow_line.is_strap and not _yanking:
				_yanking = true
				_jolt_camera(clampf(rise / (LINE_YANK * 8.0), 0.08, 0.45))
				line_yanked.emit(rise)
			elif rise < LINE_YANK * 0.2:
				_yanking = false
	if _part_pivots.has("legs"):
		# Landing legs fold up once the trailer's on a fifth wheel.
		var want := 0.32 if towed_by != null else 0.0
		if not is_equal_approx(_legs_up, want):
			_legs_up = move_toward(_legs_up, want, delta * 0.6)
			set_part_transform("legs", Transform3D(Basis.IDENTITY, Vector3(0.0, _legs_up, 0.0)))
	if dropped != null and (not is_instance_valid(dropped) or (dropped.model_point("kingpin") as Vector3).distance_to(model_point("hitch")) > 1.5):
		dropped = null
	if driver != null and towing == null and dropped == null and shape.has("hitch") and speed < -0.1 and speed > -3.0:
		# Backing under a trailer: the plate's throat lines the kingpin up,
		# and the jaws lock as it drops in.
		Coupling.guide(self)
		Coupling.try_couple(self, Coupling.AUTO_LOCK)
	skid = 0.0
	if not freeze and (driver != null or ai_controls != null):
		if TickProfile.on:
			var u := Time.get_ticks_usec()
			Breakaway.check(self, delta) # lamp posts and the like give way
			TickProfile.add(&"cars: Breakaway.check (in the above)", Time.get_ticks_usec() - u)
		else:
			Breakaway.check(self, delta) # lamp posts and the like give way
	if not freeze:
		_suspension_and_tyres(delta)
		tie_downs.apply(delta)
		_watch_tipping(delta)
	var fwd := -global_basis.z
	speed = linear_velocity.dot(fwd)
	plane_velocity = Vector2(linear_velocity.x, linear_velocity.z)
	yaw_rate = angular_velocity.y
	run_amount = clampf(absf(speed) / 42.0, 0.0, 1.0)
	# A hard knock: the velocity changed far more than the tyres could do.
	var jolt := (linear_velocity - _last_velocity).length()
	_sway_accel = (linear_velocity - _last_velocity) / delta
	# (Not in its first moments: a car placed already moving, as traffic is,
	# would read its own starting speed as a crash.)
	if jolt > 4.0 and not freeze and _age > 0.1:
		crashed.emit(jolt)
		_jolt_camera(clampf((jolt - 3.0) / 12.0, 0.15, 1.0))
	_last_velocity = linear_velocity
	if driver != null and ai_controls == null and not TrafficDensity.server:
		# (The knock only as it counts for a crash, above: not a car just placed.)
		DriveRumble.step(self, delta, jolt if not freeze and _age > 0.1 else 0.0) # (returns at once without a controller)
	if not TrafficDensity.server:
		_sway_body(delta, _sway_accel)
		_animate(delta) # (wheels turning: a server draws nothing)
	_update_lamps()
	_update_dirt()


## The body's sway on its springs, drawn: leaning out in a corner, the nose
## down braking, squatting pulling away, and a rock back as it settles, the
## weight you see move in a big driving game. The springs (and the handling,
## and everything else) are as they were; this is the body mesh alone,
## tipped over its wheels a little more than the springs alone tip it (a
## real car's are stiff: about a degree and a half in a hard corner, which
## looks like a box on wheels from a chase camera). Near cars only, on its
## own spring (SWAY_HZ, SWAY_DAMPING) so it overshoots once and settles.
## Not on a server, not on rails (the autopilot tips those itself).
const SWAY_ROLL := deg_to_rad(2.6) ## more lean per g sideways
const SWAY_PITCH := deg_to_rad(1.6) ## more dive (and squat) per g
const SWAY_MAX_G := 1.3 ## a knock harder than this sways no further
const SWAY_HZ := 1.5
const SWAY_DAMPING := 0.33 ## of critical: one visible bob back, then still
const SWAY_NEAR := 90.0 ## m from the camera
var _sway_accel := Vector3.ZERO
var _sway := Vector4.ZERO ## roll, roll speed, pitch, pitch speed (rad, rad/s)
var _swaying := false
var _sway_shown := Vector2.ZERO ## as drawn, after keeping clear of the tyres


func _sway_body(delta: float, accel: Vector3) -> void:
	if _body == null:
		return
	var near := not freeze and _age > 0.2 and camera_position(self).distance_squared_to(global_position) < SWAY_NEAR * SWAY_NEAR
	if not near:
		if _swaying:
			_swaying = false
			_sway = Vector4.ZERO
			_sway_shown = Vector2.ZERO
			_body.transform = Transform3D.IDENTITY
		return
	_swaying = true
	var b := global_basis
	var lim := SWAY_MAX_G * 9.81
	# Sideways: + to the right; along: + forward. Pushed left (turning left),
	# the body leans out, the right side down.
	var side := clampf(accel.dot(b.x), -lim, lim) / 9.81
	var along := clampf(accel.dot(-b.z), -lim, lim) / 9.81
	if wheels_down == 0:
		side = 0.0 # in the air nothing's pushing it over its wheels
		along = 0.0
	var w := TAU * SWAY_HZ
	var k := w * w
	var c := 2.0 * SWAY_DAMPING * w
	# Roll about the car's length (+ the right side up), pitch about its
	# width (+ the nose up): braking (along < 0) puts the nose down.
	# A model can set its own ("sway": [roll, pitch] degrees per g): a
	# truck's cab rides on its own springs and rocks more; a flatbed draws
	# none, as its loads sit on the real deck and would float off a drawn one.
	var roll_k := SWAY_ROLL
	var pitch_k := SWAY_PITCH
	if shape.has("sway"):
		roll_k = deg_to_rad(float(shape["sway"][0]))
		pitch_k = deg_to_rad(float(shape["sway"][1]))
	_sway.y += (k * (roll_k * side - _sway.x) - c * _sway.y) * delta
	_sway.x += _sway.y * delta
	_sway.w += (k * (pitch_k * along - _sway.z) - c * _sway.w) * delta
	_sway.z += _sway.w * delta
	_apply_sway()


## The arches are cut this far over a tyre at rest (CarBuilder._arch_radius),
## and the sway keeps SWAY_CLEAR of it free.
const ARCH_GAP := 0.055
const SWAY_CLEAR := 0.012


## How far toward the loaded wheels the body turns about (0 the middle, 1
## right over them): leaning, more lifting off the inside wheels than
## sinking onto the outside ones; diving, the nose down and the tail up
## about evenly. Lifting never meets a tyre, so the lean shows on the
## tightest arches; the rest sinks no further than the arch allows.
const SWAY_ROLL_OVER := 0.55
const SWAY_PITCH_OVER := 0.35


func _apply_sway() -> void:
	var lean := _sway.x
	var dip := _sway.z
	var front := float(shape.get("front_axle", -1.3))
	var rear := float(shape.get("rear_axle", 1.3))
	var mid := (front + rear) * 0.5
	var half_track := 0.0
	for m in _mounts:
		half_track = maxf(half_track, absf(m.x))
	# (The point moves only as the lean or dip passes through nothing, so
	# there's no step.) Lean < 0 is the right side down; dip < 0 the nose.
	var pivot := Vector3(-signf(lean) * half_track * SWAY_ROLL_OVER, wheel_radius,
		lerpf(mid, front if dip < 0.0 else rear, SWAY_PITCH_OVER))
	# Never down onto a tyre: each arch comes down by about lean * x - dip * z
	# (from the pivot), and has what the springs haven't already taken of its
	# gap (a wheel pushed up into its arch, past where it sits at rest).
	var scale := 1.0
	for i in _n:
		if _is_leg[i]:
			continue
		var m := _mounts[i]
		var down := -(lean * (m.x - pivot.x) - dip * (m.z - pivot.z))
		if down <= 0.0:
			continue
		var room := ARCH_GAP - SWAY_CLEAR - maxf(0.0, _travel_of[i] - _wheel_drop[i])
		scale = minf(scale, maxf(room, 0.0) / down)
	_sway_shown = Vector2(lean, dip) * scale
	var rot := Basis(Vector3.BACK, _sway_shown.x) * Basis(Vector3.RIGHT, _sway_shown.y)
	_body.transform = Transform3D(rot, pivot - rot * pivot)


## Holds the drawn body at this sway (rad: lean, + the right side up; dip,
## + the nose up), for tools/car_studio.gd to photograph.
func pose_sway(lean: float, dip: float) -> void:
	_sway = Vector4(lean, 0.0, dip, 0.0)
	_apply_sway()


## How far the drawn body is tipped over its wheels by the sway (rad: lean,
## + the right side up; dip, + the nose up), for tools.
func body_sway() -> Vector2:
	return _sway_shown


## On rails or let go (see `rail`). Let go, it carries on moving as it was
## on rails: `vel` is how fast it was going (the kinematic body's own
## velocity is the move it made last step, which Jolt keeps), and its
## springs start where they'd settle with the car sitting at the road
## height it was placed at.
func set_rail(on: bool) -> void:
	if on == rail:
		return
	if resting:
		resting = false
		_still_time = 0.0
	if on:
		rail = true
		_sway_accel = Vector3.ZERO # (not worked out on rails: the tyre sound reads it)
		if _swaying:
			# The autopilot tips the whole car on rails: the body level on it.
			_swaying = false
			_sway = Vector4.ZERO
			_sway_shown = Vector2.ZERO
			_body.transform = Transform3D.IDENTITY
		# A car just made is held static for its first steps, then kinematic:
		# a body made kinematic straight away is moved as if from wherever the
		# physics last had it (for a car just made, the middle of the map: a
		# sweep across town at a hundred thousand m/s in one step), where a
		# static one is simply put there (see _rail_step). A car that's been
		# driving is already where the physics has it.
		var fresh := _age < 0.5
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC if fresh else RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		_rail_settle = 2 if fresh else 0
		_parked_time = 0.0
		for i in _n:
			_wheel_spin[i] = 0.0
			_slide[i] = 0.0
		skid = 0.0
	else:
		var v := linear_velocity if _rail_settle == 0 else -global_basis.z * rail_speed
		var w := angular_velocity if _rail_settle == 0 else Vector3.ZERO
		if v.length_squared() > 90.0 * 90.0:
			v = -global_basis.z * rail_speed
			w = Vector3.ZERO
		_rail_settle = 0
		rail = false
		freeze = false
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC # (parked cars far off freeze static)
		linear_velocity = v
		angular_velocity = Vector3(0.0, w.y, 0.0)
		_last_velocity = v
		for i in _n:
			_compress[i] = _travel_of[i]
			_wheel_drop[i] = _travel_of[i]
	sleeping = false


## Resting (`resting`): a vehicle stopped with nobody driving it, or with
## a computer driver told to stop (a cruiser at the end of a chase, the fire
## engine at a call), held still where it stands, frozen, its springs and
## tyres not worked out, until something comes near enough to touch it: a
## pile-up of a dozen stopped vehicles round the player cost a laptop most
## of its frame doing nothing (tools/pileup_check.gd). Moving traffic is
## the rails' (set_rail), not this.
## Still this long (s) before resting.
const REST_AFTER := 1.0
## Woken when anything moving (another car, on rails or not) would come
## within REST_MARGIN (m) of it in the next REST_AHEAD seconds, going on as
## it's going (the rails' look ahead: TrafficManager._touch_coming).
const REST_AHEAD := 1.1
const REST_MARGIN := 0.6
## A mover is anything going faster than this (m/s, or rad/s turning).
const REST_MOVING := 0.3
var _still_time := 0.0
static var _rest_movers: Array[Car] = []
static var _rest_movers_frame := -1


## Whether this car is one that may rest now, its stillness aside.
func _may_rest() -> bool:
	if rest_off or rail or driver != null or _throttle != 0.0 or free_rolling or _age < 2.0:
		return false
	if tool != null or tow_line != null or towing != null or towed_by != null or dropped != null:
		return false
	# An autopilot only once it's told to stop (moving traffic waiting at a
	# light is the rails'); any other computer driver while it's off the
	# pedals (_throttle, both ways).
	if ai_controls is CarAutopilot and (ai_controls as CarAutopilot).mode != CarAutopilot.Mode.IDLE:
		return false
	return true


## Held still by something (parked far off, on rails, put on a tow truck's
## deck): not to be hooked, lifted or strapped. A resting car isn't held:
## it's an ordinary stopped car, woken when anything takes hold of it.
static func held(b: RigidBody3D) -> bool:
	return b.freeze and not (b is Car and (b as Car).resting)


## Keeps it awake (and wakes it) for `secs`: something's about to push or
## pull it that the look ahead can't see (a winch line hooked to it).
func keep_awake(secs := 0.5) -> void:
	_still_time = minf(_still_time, -secs)
	if resting:
		_wake_rest()


## The resting part of a step: true if it rested (nothing more to do).
func _rest_step(delta: float) -> bool:
	if resting and not freeze:
		# Let go by someone else (a tow truck putting it down, a coupling):
		# awake, its springs worked out again from here.
		resting = false
		_still_time = minf(_still_time, 0.0)
	if resting:
		if _may_rest() and not _touch_coming_rest():
			# (Lamps still lit, flashing: the hazards, a cruiser's lights.)
			speed = 0.0
			plane_velocity = Vector2.ZERO
			yaw_rate = 0.0
			skid = 0.0
			_last_velocity = Vector3.ZERO
			_update_lamps()
			return true
		if driver != null or ground_below(self):
			_wake_rest()
		return false
	if freeze or not _may_rest() or wheels_down < _n \
			or linear_velocity.length_squared() > 0.05 * 0.05 or angular_velocity.length_squared() > 0.05 * 0.05:
		_still_time = minf(_still_time, 0.0)
		if not freeze and _still_time < 0.0:
			_still_time = minf(_still_time + delta, 0.0)
		return false
	_still_time += delta
	if _still_time < REST_AFTER or _touch_coming_rest():
		return false
	resting = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true
	_sway_body(delta, Vector3.ZERO) # (frozen: the drawn body set level)
	return true


func _wake_rest() -> void:
	resting = false
	_still_time = minf(_still_time, 0.0)
	freeze = false
	_out_of_the_road()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false


## The cars moving this physics step (worked out once a step for all).
static func _movers_now() -> Array[Car]:
	var f := Engine.get_physics_frames()
	if f != _rest_movers_frame:
		_rest_movers_frame = f
		_rest_movers.clear()
		for c: Car in all:
			if c.resting or (c.freeze and not c.rail) or not c.is_inside_tree():
				continue
			if c.plane_velocity.length_squared() > REST_MOVING * REST_MOVING or absf(c.yaw_rate) > REST_MOVING \
					or absf(c.linear_velocity.y) > REST_MOVING:
				_rest_movers.append(c)
	return _rest_movers


## Whether anything moving will come within REST_MARGIN of this car in the
## next REST_AHEAD seconds (each a capsule, as for the rails).
func _touch_coming_rest() -> bool:
	var movers := _movers_now()
	if movers.is_empty():
		return false
	var p := Vector2(global_position.x, global_position.z)
	var f3 := -global_basis.z
	var f := Vector2(f3.x, f3.z).normalized()
	var hl := float(shape.get("length", 4.6)) * 0.5
	var hw := float(shape.get("width", 1.8)) * 0.5
	for m: Car in movers:
		if m == self:
			continue
		var mp := Vector2(m.global_position.x, m.global_position.z)
		var mv := m.plane_velocity
		var mhl := float(m.shape.get("length", 4.6)) * 0.5
		var mhw := float(m.shape.get("width", 1.8)) * 0.5
		if mp.distance_to(p) - (hl + mhl + REST_MARGIN) > mv.length() * REST_AHEAD:
			continue
		var mf3 := -m.global_basis.z
		var mf := Vector2(mf3.x, mf3.z).normalized()
		var n := clampi(ceili(mv.length() * REST_AHEAD / 1.5), 1, 16)
		for k in n + 1:
			var b := mp + mv * (REST_AHEAD * k / n)
			if TrafficManager._seg_dist(p - f * (hl - hw), p + f * (hl - hw), b - mf * (mhl - mhw), b + mf * (mhl - mhw)) < hw + mhw + REST_MARGIN:
				return true
	return false


## One step on rails: the autopilot has placed it; what the car shows and
## tells others follows from where it went.
func _rail_step(delta: float) -> void:
	if _rail_settle > 0:
		_rail_settle -= 1
		if _rail_settle == 0:
			freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	var v := linear_velocity if _rail_settle == 0 else -global_basis.z * rail_speed
	if net_puppet:
		v = net_velocity
	elif v.length_squared() > 90.0 * 90.0:
		v = -global_basis.z * rail_speed # (never: a move no car could make in a step)
	var fwd := -global_basis.z
	speed = v.dot(fwd)
	plane_velocity = Vector2(v.x, v.z)
	var yaw := angular_velocity.y
	yaw_rate = yaw
	run_amount = clampf(absf(speed) / 42.0, 0.0, 1.0)
	_last_velocity = v
	# The front wheels turned for the curve it's on (a bicycle's angle).
	var wb := maxf(1.5, absf(float(shape.get("front_axle", -1.4)) - float(shape.get("rear_axle", 1.4))))
	if not net_puppet:
		steer_angle = atan(wb * yaw / maxf(absf(speed), 1.0)) * signf(speed) if absf(speed) > 0.3 else steer_angle
	if not net_puppet:
		gear = 1
		brake_applied = 1.0 if rail_decel > 0.6 or absf(speed) < 0.3 else 0.0
		skid = 0.0
	wheels_down = _n
	if not TrafficDensity.server:
		for i in _n:
			_wheel_drop[i] = _travel_of[i]
		_animate(delta)
	_update_lamps()
## head) shakes, if the camera's on this vehicle.
func _jolt_camera(amount: float) -> void:
	if driver == null:
		return
	var cam := get_viewport().get_camera_3d()
	var rig := cam.get_parent() as CameraRig if cam != null else null
	if rig != null and rig.target == self:
		rig.jolt(amount)


## Rubber on the road and smoke off any tyre sliding hard on the ground
## (not on another vehicle's deck); ruts and flung mud off it.
func _tyre_fx() -> void:
	for i in _n:
		if _is_leg[i]:
			continue
		var hit: Variant = _hits[i]
		if hit != null and _kind[i] != GroundMap.PAVED:
			_mud_fx(i, hit)
			continue
		var on_road := hit != null and not ((hit as Dictionary)["collider"] is RigidBody3D)
		# Weighted by how hard the tyre's pressed down: a wheel the body has
		# rolled the weight off can read as sliding but leaves next to nothing.
		var amount := _slide[i] * clampf(_loads[i] / maxf(_static_load[i], 1.0), 0.0, 1.3)
		if on_road and amount >= 0.4:
			var fx := TyreFx.get_for(self)
			if fx == null:
				return
			var h: Dictionary = hit
			# Smoke needs rubber scrubbing over the road fast: a wheel spun
			# hard, or a slide at speed. Creeping about, a tyre can squeal and
			# mark the road but hardly smokes.
			var scrub := maxf(_wheel_spin[i], absf(speed) * _slide[i])
			var smoke := smoothstep(3.0, 8.0, scrub)
			fx.slide(_fx_key[i], h["position"], h["normal"], _half_tread[i] * 1.8, clampf(amount, 0.0, 1.0), linear_velocity, smoke)
			_marking[i] = true
		elif _marking[i] and (amount < 0.25 or not on_road):
			# Stopped sliding (or left the road): the next mark is a new strip.
			_marking[i] = false
			var fx := TyreFx.get_for(self)
			if fx != null:
				fx.lift(_fx_key[i])


## A tyre off the pavement: a rut where it rolls through soft ground (or
## where it slides or spins on firmer grass), and clods thrown up behind a
## spinning wheel and off one going fast.
func _mud_fx(i: int, hit: Dictionary) -> void:
	var gk: Dictionary = GroundMap.KINDS[_kind[i]]
	var soft := float(gk["soft"])
	var fx := TyreFx.get_for(self)
	if fx == null:
		return
	var key := _fx_key[i] + "r"
	var p: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	var moving := absf(speed) > 0.3 or _wheel_spin[i] > 0.3
	var marks := soft >= 0.5 or _slide[i] > 0.3 or _wheel_spin[i] > 0.3
	if moving and marks and _loads[i] > _static_load[i] * 0.2:
		var depth := clampf(_sink[i] / 0.1, 0.0, 1.0)
		fx.rut(key, p + n * -minf(_sink[i], 0.05), n, _half_tread[i] * 1.8, soft * (0.35 + 0.5 * depth), gk["mud"])
	elif not moving or not marks:
		fx.lift(key)
	var rate := soft * (_wheel_spin[i] * 0.35 + maxf(0.0, absf(speed) - 4.0) * 0.03)
	if rate > 0.0 and randf() < minf(rate, 1.5):
		var back := global_basis.z * signf(_throttle if _throttle != 0.0 else speed)
		var v := linear_velocity * 0.7 + back * (_wheel_spin[i] * 0.8 + randf_range(0.5, 2.0)) \
			+ Vector3(randf_range(-0.8, 0.8), randf_range(1.5, 3.5), randf_range(-0.8, 0.8))
		var at := p + n * 0.1 + global_basis.z * signf(speed + 0.01) * _radius[i] * 0.5
		fx.fling(at, v, gk["mud"])


## The mud overlay: on while there's mud to show, its amount kept up to
## date (in steps, not every frame).
func _update_dirt() -> void:
	if absf(dirt - _dirt_shown) < 0.02 and not (dirt <= 0.0 and _dirt_shown > 0.0):
		return
	var on := dirt > 0.02
	if _mud_material == null:
		_mud_material = ShaderMaterial.new()
		_mud_material.shader = load("res://shaders/car_mud.gdshader")
	var c := dirt_colour.srgb_to_linear()
	for m in _dirt_meshes:
		var cur := m.material_overlay
		if cur != null and cur != _mud_material and cur is ShaderMaterial:
			# Paint's overlay is on the body (PaintCoverage): the mud rides
			# along as its next pass, so both show.
			(cur as ShaderMaterial).next_pass = _mud_material if on else null
		else:
			m.material_overlay = _mud_material if on else null
		if on:
			m.set_instance_shader_parameter("dirt", dirt)
			m.set_instance_shader_parameter("mud_colour", Vector3(c.r, c.g, c.b))
	_dirt_shown = dirt if on else 0.0


## The mud overlay while there's mud showing, or null: PaintCoverage
## chains it after its own overlay so paint and mud show together.
func mud_overlay() -> Material:
	return _mud_material if _dirt_shown > 0.0 else null


## Brake lights while the brakes are on (a trailer's with its tractor's),
## reversing lights in reverse.
func _update_lamps() -> void:
	if _lamps.is_empty():
		return
	# A computer driver (ai_controls) lights them the same as a person.
	var driven := driver != null or ai_controls != null
	var live := driven or towed_by != null
	var braking := live and brake_applied > 0.05
	var reversing := false
	if driven:
		reversing = gear < 0
	elif towed_by != null:
		reversing = towed_by.gear < 0
	if _lamps.has(LampGlow.BRAKE):
		(_lamps[LampGlow.BRAKE] as Node3D).visible = braking
	if _lamps.has(LampGlow.REVERSE):
		(_lamps[LampGlow.REVERSE] as Node3D).visible = reversing
	var side := signal_shown()
	var lit := side != 0 and LampGlow.blink(Time.get_ticks_msec() * 0.001 + float(get_instance_id() % 97) * 0.13)
	if _lamps.has(LampGlow.LEFT):
		(_lamps[LampGlow.LEFT] as Node3D).visible = lit and side < 0
	if _lamps.has(LampGlow.RIGHT):
		(_lamps[LampGlow.RIGHT] as Node3D).visible = lit and side > 0


## Which way it's signalling (-1 left, 1 right, 0 not): a computer driver's
## turn signal.
func signal_shown() -> int:
	var ap := ai_controls as CarAutopilot
	return ap.civil.turn_signal if ap != null and ap.civil != null else 0


## True while the brake lights are lit (for tests and the HUD).
func brake_lights_on() -> bool:
	return _lamps.has(LampGlow.BRAKE) and (_lamps[LampGlow.BRAKE] as Node3D).visible


func _read_controls(delta: float) -> void:
	var steer_target := 0.0
	var accel := 0.0
	var brake_in := 0.0
	_handbrake = false
	manual_gears = false # (only the player's own driving shifts by hand)
	if ai_controls is CarAutopilot:
		# (Read typed: the usual case, every step for every computer driver.)
		var ap := ai_controls as CarAutopilot
		accel = clampf(ap.throttle, 0.0, 1.0)
		brake_in = clampf(ap.brake, 0.0, 1.0)
		steer_target = clampf(ap.steer, -1.0, 1.0)
		_handbrake = ap.handbrake
		_parked_time = 0.0 # driven: never held still as parked
	elif ai_controls != null:
		accel = clampf(float(ai_controls.get(&"throttle")), 0.0, 1.0)
		brake_in = clampf(float(ai_controls.get(&"brake")), 0.0, 1.0)
		steer_target = clampf(float(ai_controls.get(&"steer")), -1.0, 1.0)
		_handbrake = bool(ai_controls.get(&"handbrake"))
		_parked_time = 0.0 # driven: never held still as parked
	elif driver != null and (controls_held or (GamePause.held() and not net_puppet)):
		# A menu is up (a drive-thru, say; online, the pause menu or the
		# chat box, where the town doesn't stop): held still once it's
		# nearly stopped, and till then let coast, straight, off the pedals
		# (a handbrake at speed would spin it).
		_handbrake = linear_velocity.length() < 3.0
	elif driver != null:
		accel = Input.get_action_strength("accelerate")
		brake_in = Input.get_action_strength("brake_reverse")
		steer_target = Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
		# (RB is the handbrake, but in a forklift held RB works the forks.)
		_handbrake = Input.is_action_pressed("handbrake") and not (tool != null and tool.levers_held())
		manual_gears = DriveSettings.manual_on()
		if manual_gears:
			if Input.is_action_just_pressed("shift_up"):
				shift_request = 1
			elif Input.is_action_just_pressed("shift_down"):
				shift_request = -1
	# The pedal: a real one gives more of the engine early in its travel
	# (PEDAL_CURVE). Flat out is flat out, so a keyboard's no different.
	# The player's foot (a tool's forced help stands in for one): the
	# computer drivers' throttle is tuned to the engine straight.
	if (driver != null and ai_controls == null) or steer_assist >= 0:
		accel = 1.0 - pow(1.0 - accel, PEDAL_CURVE)
	var stick := stick_steer == 1 or (stick_steer < 0 and driver != null and ai_controls == null and InputDevice.controller)
	if stick:
		steer_target = _stick_steer(steer_target)
	if (driver != null and ai_controls == null) or steer_weight == 1:
		# The weight in the wheel: it eases into a turn and out of it, slower
		# the heavier the vehicle (STEER_EASE), rather than starting and
		# stopping dead.
		var ease_t := _steer_ease_time()
		if stick:
			ease_t += _stick_settle()
		_steer_eased = lerpf(_steer_eased, steer_target, 1.0 - exp(-delta / ease_t))
		steer_target = _steer_eased
	else:
		_steer_eased = steer_target
	var st: Dictionary = spec["steering"]
	# Steering wheel: turns in at its speed, centres a bit faster.
	var rate := float(st["speed"]) if absf(steer_target) > absf(_steer_in) and signf(steer_target) == signf(_steer_in) or _steer_in == 0.0 else float(st["return"])
	if stick:
		rate *= STICK_RATE * DriveSettings.speed_scale()
	_steer_in = move_toward(_steer_in, steer_target, rate * delta)
	var kmh := absf(speed) * 3.6
	# Less lock the faster it goes, down to high_speed_degrees by lock_kmh
	# (100 km/h for a road vehicle; a forklift's top speed for a forklift).
	var steer_help := _help_level(steer_assist, DriveSettings.steering_level())
	var fast_lock := float(st["high_speed_degrees"])
	var players := steer_assist >= 0 or (driver != null and ai_controls == null) # (a tool forcing it stands in for a player)
	if (steer_help == 0 or steer_help == 1) and players:
		# The help off (and "some", partly): more of the wheel at speed
		# (OFF_LOCK_AT_SPEED), the player's, not the computer drivers'.
		fast_lock = minf(fast_lock * OFF_LOCK_AT_SPEED, float(st["max_degrees"]))
	var lock := deg_to_rad(lerpf(float(st["max_degrees"]), fast_lock, smoothstep(0.0, float(st.get("lock_kmh", 100.0)), kmh)))
	if steer_help > 0:
		var helped := _assisted_lock(lock, steer_help)
		# "Some" is a rung between full and off, not full with a little more:
		# SOME_LOCK of the way from the help's lock to the car's own.
		lock = lerpf(helped, maxf(lock, helped), SOME_LOCK) if steer_help == 1 and players else helped
	steer_angle = _steer_in * lock
	if steer_help > 0:
		steer_angle = _front_at_peak(steer_angle, steer_help)

	# W/RT drives forward and S/LT brakes; once stopped, S/LT reverses.
	_throttle = 0.0
	_brake = 0.0
	if speed > 0.6:
		_throttle = accel
		_brake = brake_in
	elif speed < -0.6:
		_throttle = -brake_in
		_brake = accel
	elif accel > 0.05:
		_throttle = accel
	elif brake_in > 0.05:
		_throttle = -brake_in
	if drive_mode == "4L" and _throttle != 0.0:
		# Low range: the driver feathers it, easing off while the wheels
		# spin and back on while they bite, so a floored pedal crawls out
		# instead of digging in (in 4L the push is far more than the grip).
		var spin := 0.0
		for i in _n:
			if _drive_share[i] > 0.0:
				spin = maxf(spin, _wheel_spin[i])
		_feather = clampf(_feather + (-0.6 if spin > 0.3 else 0.15) * delta, 0.05, 1.0)
		_throttle *= _feather
	else:
		_feather = 1.0
	if driver == null and ai_controls == null:
		if towed_by != null:
			# A trailer brakes with its tractor (air brakes and spring brakes).
			_brake = towed_by.brake_applied
			_handbrake = towed_by.handbrake_on
		elif free_rolling:
			_brake = 0.0
			_handbrake = false
		else:
			_brake = 1.0
			_handbrake = true
	var traction_help := _help_level(traction_assist, DriveSettings.traction_level()) if _throttle > 0.0 else 0
	if traction_help > 0:
		_throttle *= _traction_help(delta, traction_help)
	if tool != null and tool.holds_still():
		_throttle = 0.0
	brake_applied = _brake
	handbrake_on = _handbrake


## How much help (0 off, 1 some, 2 full) a help set to `forced` (Car's
## steer_assist or traction_assist) gives: the player's own setting
## (`chosen`, from DriveSettings) when it's left to them and the player
## drives, none for the computer drivers.
func _help_level(forced: int, chosen: int) -> int:
	match forced:
		0:
			return 0
		1:
			return 2
		2:
			return 1
	return chosen if driver != null and ai_controls == null else 0


## The weight in the player's steering (seconds the wheel takes to ease
## into a turn): a light car's is barely there, a big SUV's you feel, a
## truck's or a bus's takes a moment to wind on. Not the computer drivers'
## (traffic is tuned to its steering as it is).
const STEER_EASE := Vector2(0.03, 0.08) ## at 1000 kg and 3000 kg
const STEER_EASE_HEAVY := 0.16 ## by 9000 kg
var _steer_eased := 0.0
## The weight in the steering for a computer driver too: 1 (tools), or -1
## (the usual: only a person's).
var steer_weight := -1


func _steer_ease_time() -> float:
	return lerpf(STEER_EASE.x, STEER_EASE.y, smoothstep(1000.0, 3000.0, mass)) \
		+ (STEER_EASE_HEAVY - STEER_EASE.y) * smoothstep(3000.0, 9000.0, mass)


## A stick, not a key: the wheel follows it this much quicker. The steering
## wheel's own speed (CarModels "steering" speed and return) is there to
## turn a key's all-or-nothing into a turn of the wheel; a stick already
## goes over at the thumb's speed, and a wheel that trails it feels like
## steering through a sponge. Times the player's steering speed
## (DriveSettings.speed_scale: 1 to start).
const STICK_RATE := 1.6
## At speed, how much of the stick's travel is the fine part: the first
## half of the stick turns the wheel about two fifths of the way (lane
## changes, a long bend on the highway), the rest goes to full lock.
## Parking and tight turns it's straight across (STICK_CURVE_KMH). Times
## the player's stick curve (DriveSettings.curve_scale: 0 straight, 1 to
## start, 1.67 lots). It was 0.5 (now "lots"): the middle of the stick
## barely turned the car at 140 and its outer part four times as hard, so
## a highway bend that needed more than half the stick came on in a lurch
## (Joe, 2026-12-31, on a pad: "the turning or adjusting on the roads is a
## little jarring"; tools/pad_feel.gd --holds). The deadzone is the input
## map's (DriveSettings.deadzone).
const STICK_CURVE := 0.3
const STICK_CURVE_KMH := Vector2(25.0, 90.0)
## And at speed the wheel follows the stick a touch behind it (seconds, on
## top of STEER_EASE, from STICK_SETTLE_KMH.x to all of it by .y). A thumb
## puts the stick over in a tenth of a second, and a wheel snapped round
## that fast at 140 swings a car's nose past the turn and back: the
## Civique's yaw overshot its settled turn by 55% in an S-bend, the
## Halfton's 75%; now 9% and 32% (tools/pad_feel.gd). Not while the tail's
## out (STICK_SETTLE_SLIDE): catching a slide wants the wheel now. Over the
## player's steering speed (DriveSettings.speed_scale): "quicker" trails
## less, "slower" more.
const STICK_SETTLE := 0.16
const STICK_SETTLE_KMH := Vector2(50.0, 130.0)
const STICK_SETTLE_SLIDE := Vector2(deg_to_rad(2.0), deg_to_rad(5.0))


## How far behind the stick the wheel follows at this speed (STICK_SETTLE).
func _stick_settle() -> float:
	var k := smoothstep(STICK_SETTLE_KMH.x, STICK_SETTLE_KMH.y, absf(speed) * 3.6)
	if k <= 0.0:
		return 0.0
	var fwd := -global_basis.z
	var flat := Vector2(fwd.x, fwd.z)
	if plane_velocity.length() > 3.0 and flat.length() > 0.1:
		k *= 1.0 - smoothstep(STICK_SETTLE_SLIDE.x, STICK_SETTLE_SLIDE.y, absf(flat.angle_to(plane_velocity)))
	return STICK_SETTLE * k / DriveSettings.speed_scale()


## The stick's steer (-1..1) through the response curve above.
func _stick_steer(x: float) -> float:
	var k := STICK_CURVE * DriveSettings.curve_scale() * smoothstep(STICK_CURVE_KMH.x, STICK_CURVE_KMH.y, absf(speed) * 3.6)
	return x * (1.0 - k + k * x * x)


## Engine torque (N m) at an rpm, from the curve.
## The player's traction help: the tail can step out this far (radians)
## under power before the throttle is eased, and by TRACTION_SPAN more
## it's down to TRACTION_FLOOR of what's asked. Not with the handbrake
## held, or for DRIFT_GRACE s after: a drift is meant.
const TRACTION_FROM := deg_to_rad(5.0)
const TRACTION_SPAN := deg_to_rad(7.0)
## "Some" traction help lets a slide you're holding through (the tail out
## up to here, the power all yours) and only eases off a big one.
const TRACTION_FROM_SOME := deg_to_rad(9.0)
const TRACTION_SPAN_SOME := deg_to_rad(10.0)
const TRACTION_FLOOR := 0.0
const DRIFT_GRACE := 1.5
## And the driven tyres spinning (m/s of tread ahead of the road): full
## help eases the power from SPIN_HELP.x, so a launch just chirps them;
## some lets them spin to SPIN_HELP.y first; off, a strong car lights them
## up from a standstill (a burnout).
const SPIN_HELP := Vector2(0.4, 1.8)
const SPIN_HELP_SPAN := 2.0
var _since_handbrake := 10.0


## How much of the throttle gets through, 0..1. A keyboard throttle is all
## or nothing, so out of a corner flat out with the wheel turned a strong
## rear-drive car swaps ends every time (tools/hot_lap.gd): this eases the
## power once its tail is well out, the way traction control does, and
## lets it back as the car straightens.
func _traction_help(delta: float, level := 2) -> float:
	_since_handbrake = 0.0 if _handbrake else _since_handbrake + delta
	if _since_handbrake < DRIFT_GRACE:
		return 1.0
	var spin_from := SPIN_HELP.x if level >= 2 else SPIN_HELP.y
	var spun := clampf(1.0 - (_driven_spin() - spin_from) / SPIN_HELP_SPAN, 0.0, 1.0)
	# Not in the mud or sand: there the tyres have to spin to dig through
	# (the traction help would bog the car down where it stands).
	spun = lerpf(spun, 1.0, smoothstep(0.3, 0.8, ground_soft))
	if speed < 3.0:
		return spun
	var fwd := -global_basis.z
	var flat := Vector2(fwd.x, fwd.z)
	if plane_velocity.length() < 3.0 or flat.length() < 0.1:
		return spun
	var slide := absf(flat.angle_to(plane_velocity))
	var from := TRACTION_FROM if level >= 2 else TRACTION_FROM_SOME
	var span := TRACTION_SPAN if level >= 2 else TRACTION_SPAN_SOME
	return minf(spun, clampf(1.0 - (slide - from) / span * (1.0 - TRACTION_FLOOR), TRACTION_FLOOR, 1.0))


## How much of the grip a full turn of the wheel asks for, at speed: a bit
## over all of it, so full lock is the tightest the car can go, with the
## tyres just past their best (it still squeals and pushes wide).
const ASSIST_GRIP := 1.2
## "Some" steering help: a third more, so a hard turn of the wheel
## can push the tyres past their peak and start a slide, but a tap of the
## stick at speed still can't throw the car round.
const ASSIST_GRIP_SOME := 1.6
## And "some" goes this share of the way from that to the car's own lock
## with the help off (OFF_LOCK_AT_SPEED), the player's only: at 80 and 140
## km/h "some" used to turn the car barely more than "full" (13 degrees a
## second in a lane change against 10, and 33 off), so there was no rung
## between a car that can't slide and one that spins (tools/steer_feel.gd).
const SOME_LOCK := 0.3
## Below this (m/s) the lock is the car's own (parking, tight turns).
const ASSIST_FROM := 4.0
## Where the help holds the front tyres (_front_at_peak): this far up
## tanh(stiffness x slip / grip), 0.83 of their grip at 1.2 (0.96 at 2,
## where they start to let go, FALLOFF_FROM). Held nearer the peak (1.6),
## full stick at 140 swung the nose 60% past the turn and the tail out 4 to
## 9 degrees before it settled; at 1.2 the Civique holds 0.75 g at 140 with
## its tail 3 degrees out (tools/speed_feel.gd). "Some" lets them this many
## times further, so a hard swerve puts the tail out 20 to 26 degrees for
## you to catch, and it catches it if you don't (1.6 spun the Civique, the
## Pony GT and the Corollary swerving at 140).
const FRONT_PEAK_OVER := 1.2
const FRONT_PEAK_SOME := 1.3
## And the lock the whole stick asks for at speed has this share of that
## slip on top of what the turn itself takes (ASSIST_GRIP), so the stick's
## end reaches the tyres' grip while its middle stays gentle: half the
## stick pulls about 0.37 g at 140, was 0.2 (twice this made it 0.64 g:
## twitchy).
const ASSIST_SLIP := 0.3
## Both come in over these speeds (km/h). In town the front tyres pushed
## past their peak scrub a tight corner round: held under it, the Civique
## at 45 km/h on full lock turned a 21 m circle, not 13 (tools/turn_check.gd).
const PEAK_KMH := Vector2(50.0, 90.0)


## With the steering help off, full lock at speed is this many times the
## model's high_speed_degrees: enough to push the front tyres well past
## their grip at 140, so a hard swerve, and above all lifting off in one,
## can throw the back out (Joe, 2026-12-01: "going 140 with all assists
## off and swerving full lock I cannot make the car break traction").
const OFF_LOCK_AT_SPEED := 2.0


## How far past where its inside wheels lift (lift_g) the steering help
## lets a truck's lock go, as the lock works it out (the wheels turned, not
## the corner the rig actually makes, which is wider): full keeps all the
## wheels on the road, some lets the inside ones come up so you feel it
## and back off (tools/truck_test.gd "tip"). With the help off, nothing.
const TIP_HELP := 1.0
const TIP_HELP_SOME := 1.4


## The player's steering at speed: full lock is as much as the tyres can
## use there, not the car's whole lock. Without it, at 50 km/h a tap of the
## key (or the stick pushed over) turns the wheels three times further
## than the tyres can follow: the nose washes out or the tail snaps round,
## and a keyboard player spins down a straight street correcting it
## (tools/hot_lap.gd). The car's own lock comes back for catching a slide
## (steering toward where it's sliding, as far again as it's sideways) and
## with the handbrake on (a handbrake turn).
func _assisted_lock(lock: float, level := 2) -> float:
	var v := absf(speed)
	if v < ASSIST_FROM or _handbrake:
		return lock
	var wb := absf(float(shape.get("rear_axle", 1.3)) - float(shape.get("front_axle", -1.3)))
	var grip := float((spec["tyres"] as Dictionary).get("grip", 1.0))
	var g := grip * (ASSIST_GRIP if level >= 2 else ASSIST_GRIP_SOME)
	# A loaded truck tips before its tyres let go: the help keeps it under
	# where its inside wheels lift (full), or lets them just lift (some).
	g = minf(g, lift_g() * (TIP_HELP if level >= 2 else TIP_HELP_SOME))
	var grip_lock := atan(wb * 9.81 * g / (v * v))
	if _tip_free():
		# And the front tyres have to slip to turn: some of the slip where
		# they bite hardest, so the whole stick reaches their grip
		# (_front_at_peak then keeps them there).
		grip_lock += _front_peak_slip() * ASSIST_SLIP * smoothstep(PEAK_KMH.x, PEAK_KMH.y, v * 3.6)
	# Sliding: the angle from the nose to where it's really going (+ left).
	var fwd := -global_basis.z
	var flat := Vector2(fwd.x, fwd.z)
	var slide := 0.0
	if plane_velocity.length() > 2.0 and flat.length() > 0.1:
		# Ground (x, z) with y down the screen: a left turn is negative.
		slide = -flat.angle_to(plane_velocity) * signf(speed)
	if signf(_steer_in) == signf(slide):
		grip_lock += absf(slide)
	return minf(lock, maxf(grip_lock, deg_to_rad(1.5)))


## The front tyres' slip (radians) where the steering help holds them: the
## share FRONT_PEAK_OVER of the way up their grip curve, tanh(stiffness x
## slip / grip), where it's at its best before it starts to let go
## (FALLOFF_FROM), from the weight on them.
func _front_peak_slip() -> float:
	var tyres: Dictionary = spec["tyres"]
	var body: Dictionary = spec["body"]
	var cap := float(tyres.get("grip", 1.0)) * grip_factor * mass * float(body.get("weight_front", 0.55)) * 9.81
	return atan(FRONT_PEAK_OVER * cap / maxf(float(tyres.get("stiffness", 80000.0)), 1.0))


## Whether nothing on the deck makes the truck tip before its tyres let go
## (then its lock is held under where it'd tip, lift_g, not the grip).
func _tip_free() -> bool:
	return lift_g() >= float((spec["tyres"] as Dictionary).get("grip", 1.0)) * ASSIST_GRIP


## The steering help at speed, on the wheel's angle (+ left): the front tyres
## are kept at FRONT_PEAK_OVER of the slip where they bite hardest, measured
## from which way the front axle is really going, not where the car points.
## So leaning on the stick in a fast corner uses the grip the tyres have
## (the lock worked out from the speed alone, as if the tyres didn't slip,
## left a third of it unused: 0.46 g at 140 km/h, full stick, where the
## tyres give 0.8), and never asks for more than they've got, which is what
## washes the nose out or, lifting or braking, throws the tail. And once the
## tail's out, the way the front axle's going swings toward the outside of
## the turn, so the help stops turning in and straightens the wheel, then
## steers into the slide: the car catches itself, as stability control
## does (Joe, 2027-01-02: "a bit hard to control at high speeds ... racing
## and driving rewarding but not too hard"; tools/speed_feel.gd). Steering
## into a slide gets as much as the front tyres can use, and no more (more
## only slides them too). "Some" lets them go further past
## (FRONT_PEAK_SOME), so the tail can come out and you catch it.
func _front_at_peak(angle: float, level: int) -> float:
	if _handbrake or speed * 3.6 < PEAK_KMH.x or not _tip_free():
		return angle
	var fa := Vector3(0.0, center_of_mass.y, float(shape.get("front_axle", -1.3)))
	var v := linear_velocity + angular_velocity.cross(global_basis * (fa - center_of_mass))
	var local := global_basis.inverse() * v
	if -local.z < ASSIST_FROM:
		return angle
	# Which way the front axle's going, from the car's nose (+ left).
	var going := atan2(-local.x, -local.z)
	var room := _front_peak_slip() * (1.0 if level >= 2 else FRONT_PEAK_SOME)
	# From PEAK_KMH (town corners as they were).
	var k := smoothstep(PEAK_KMH.x, PEAK_KMH.y, speed * 3.6)
	var held := clampf(angle, going - room, going + room)
	return lerpf(angle, held, k)


func _torque_at(at_rpm: float) -> float:
	var curve: Array = spec["engine"]["torque"]
	if at_rpm <= float(curve[0][0]):
		return float(curve[0][1])
	for i in range(1, curve.size()):
		var a: Array = curve[i - 1]
		var b: Array = curve[i]
		if at_rpm <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (at_rpm - float(a[0])) / (float(b[0]) - float(a[0])))
	return float(curve[curve.size() - 1][1])


## The turning weight of the wheels and the engine (docs/feel.md, "The
## engine and the gearbox"). A wheel and tyre of 0.3 m is this many kg at
## its tread (bigger ones go with the square of their size), and an
## engine's turning parts (crank, flywheel) are this many kg m^2 for each
## N m of its peak torque, within ENGINE_INERTIA_RANGE ("inertia" in a
## model's engine sets its own). Through a low gear the engine weighs a lot
## at the tyres: in first a car pulls away about a fifth slower than its
## weight alone would, in top barely at all. It's also what a spinning
## tyre has to spin up.
const WHEEL_ROT_MASS := 14.0
const ENGINE_INERTIA := 0.0005
const ENGINE_INERTIA_RANGE := Vector2(0.08, 0.6)
## A driven tyre spinning on pavement pushes with this share of its grip:
## past the peak the tread slides and gives less, so once the tyres are
## lit, a strong car keeps them lit (a burnout) and it takes less throttle
## to catch them. (Soft ground takes SPIN_LOSS off as well.)
const SPIN_KEEP := 0.85
## The tread running this far (m/s) ahead of the road counts as spinning:
## the squeal, the smoke, digging in. A tyre just spinning still grips
## nearly all it can (the traction help holds it there); by SPIN_SLIDE
## it's down to SPIN_KEEP.
const SPIN_FROM := 0.5
const SPIN_SLIDE := 3.0
## However hard it's cornering, a tyre has at least this share of its grip
## to push with before it spins.
const SPIN_ROOM := 0.3
## Spinning, a tyre's tread slides along its slip: the road's pull on it
## splits between along and across as the tread runs ahead of the road
## (its spin) and across it (its sideways speed), as a real sliding tyre's
## does. So more throttle in a drift spins the tyres faster, pushes the car
## on harder and holds the back less: the throttle sets the angle and
## keeps the speed (tools/drift_throttle.gd). Across, it still holds at
## least SPIN_SIDE_FLOOR of the tyre's "spin_grip". Pavement only: soft
## ground keeps its own way (SPIN_LOSS).
const SPIN_SIDE_FLOOR := 0.5
## A tyre spinning where it stands (its tread all slip) keeps this share of
## what a spinning one rolling along does.
const SPIN_STILL := 0.85
## Pulling away floored, the push at the wheels is this many times the
## engine's own torque from a standstill, falling to the engine's as the
## wheels catch up with the revs: the flywheel's spin let in by the clutch,
## or a torque converter's multiplication. It's what lights a V8's tyres
## from a dead stop (with the traction help off) and gets a small car
## smartly off the line.
const LAUNCH_BITE := 1.5
## On the handbrake below HELD_KMH, the launch revs come up to this share of
## the redline.
const HELD_REVS := 0.75
const HELD_KMH := 15.0
## Above this the automatic shifts on the driven tyres' speed (spinning
## included) rather than the road's.
const SHAFT_KMH := 15.0
## How long the automatic holds its gear after the tyres were last lit (s):
## through a drift it stays in the gear it went up to, rather than dropping
## back on the road's speed the moment they hook up and hunting.
const LIT_HOLD := 1.5
## Going up on the spinning tyres only into a gear turning at least this
## share of the redline at the road's speed: second round a roundabout,
## not fifth with the tyres doing 200.
const SHAFT_UP_FLOOR := 0.25
## Only sideways does the automatic read the spinning tyres: sliding by
## more than this share of the speed across the car (about 10 degrees), or
## SIDEWAYS_MIN m/s, or near the top of the gear anyway. Straight on, a
## burnout off the line holds first on the road's speed (it used to go up to second at 30 km/h on the spin, bog at
## the converter's revs, and drop back to first at 49).
## The automatic's shift map (docs/feel.md, "The engine and the gearbox"):
## on a light foot (below SHIFT_FOOT.x, after PEDAL_CURVE) it goes up at SHIFT_LIGHT of the
## way from idle to the redline, and down below SHIFT_DOWN of that (or 1.4
## times idle); floored (SHIFT_FOOT.y) at the redline and below 45% of it.
## It used to go up only at the redline or on over half throttle, so a
## gentle drive ran the Civique to 6,000 rpm in every gear
## (tools/coast_check.gd "CRUISE").
const SHIFT_LIGHT := 0.3
## A diesel engine brake's pull (its power over the speed) is worked out at
## no less than this speed (m/s), so it never grows without end at a crawl.
const ENGINE_BRAKE_SLOW := 4.0
## The accelerator's travel to the engine: 1 - (1 - pedal)^PEDAL_CURVE, so a
## quarter of the pedal asks for 44% of the engine's pull at those revs and
## half for 75%, as a real throttle opens (the air flow climbs fastest in
## the first part of its travel). It was straight across, and with the
## shift map a gentle foot took the Civique 50 s to 90 km/h.
const PEDAL_CURVE := 1.5
const SHIFT_DOWN := 0.45
const SHIFT_FOOT := Vector2(0.3, 0.95)
const SIDEWAYS_SHARE := 0.17
const SIDEWAYS_MIN := 1.5


## How far the driven tyres' treads run ahead of the road (m/s), on
## average: what the engine turns with, through the differential (the
## inside one can spin up on its own in a corner).
func _driven_spin() -> float:
	var sum := 0.0
	for i in _n:
		if _drive_share[i] > 0.0:
			sum += _wheel_spin[i] * _drive_share[i]
	return sum


## What the road takes from a driven tyre (N, along the road; `push` is the
## engine's at this tyre, `cap` what the tyre grips with, `slid` what it
## grips with spinning). Gripping, the engine's push less what goes into
## turning the wheels and the engine faster; past the grip the tyre spins
## up (_wheel_spin) on what the road doesn't take, and spins down again
## when the push falls below what the sliding tread gives.
func _wheel_push(i: int, push: float, cap: float, slid: float, still_keep: float, delta: float) -> float:
	var d := -1.0 if _throttle < 0.0 else 1.0
	var ahead := push * d
	var spin := _wheel_spin[i]
	if spin <= 0.0:
		# (Only what speeds the car up spins the wheels and the engine up
		# too: at a steady speed it all reaches the road.)
		var turning := _rot_mass + _wheels_rot
		var gripping := (ahead * mass + turning * _held_back * _drive_share[i]) / (mass + turning)
		if ahead <= 0.0 or gripping <= cap:
			_wheel_spin[i] = 0.0
			return clampf(gripping, -cap, cap) * d
	var share := _drive_share[i]
	# Spinning on the spot (all slip, no roll) grips least (SPIN_STILL).
	var still := spin / (spin + absf(speed) + 0.1)
	var road := lerpf(cap, slid * lerpf(1.0, still_keep, still), smoothstep(SPIN_FROM, SPIN_SLIDE, spin))
	spin += ((ahead - road) / (_rot_mass * share + _wheel_rot[i]) - road / (mass * share)) * delta
	_wheel_spin[i] = maxf(spin, 0.0)
	return road * d


## The engine and gearbox: rpm from the driven wheels' speed, an automatic
## shift (or the player's, with `manual_gears`), and the push at the wheels
## (N, all driven wheels together).
func _drive_force(delta: float, side := 0.0) -> float:
	_rot_mass = 0.0
	if not _has_engine or stalled:
		# No engine, or one stalled by paint: nothing drives the wheels and
		# the revs fall to nothing.
		rpm = 0.0
		return 0.0
	var eng: Dictionary = spec["engine"]
	var box: Dictionary = spec["gearbox"]
	var ratios: Array = box["ratios"]
	var idle := float(eng["idle_rpm"])
	var redline := float(eng["redline_rpm"])
	var final := float(box["final"])
	if _throttle < 0.0:
		gear = -1
	elif gear < 1:
		gear = 1
	var ratio := (float(box["reverse"]) if gear < 0 else float(ratios[gear - 1])) * final
	var wheel_rpm := absf(speed) / wheel_radius * 60.0 / TAU
	var engine_rpm := wheel_rpm * ratio
	# The engine turns with the driven wheels, and a spinning tyre turns
	# faster than the road (_wheel_push): the revs climb in a burnout. The
	# automatic shifts by the road's speed, so it holds first and bounces
	# off the limiter rather than running up the gears standing still.
	var turning_rpm := (absf(speed) + _driven_spin()) / wheel_radius * 60.0 / TAU * ratio
	# Automatic shifts: up at the redline, or (pushing on) as soon as the
	# next gear pulls as hard, so a car whose air drag holds it below the
	# redline still finds top gear; floored, down (kickdown) when the gear
	# below pulls a tenth harder; and down when the revs fall away.
	_shift_timer = maxf(0.0, _shift_timer - delta)
	_lit_hold = maxf(0.0, _lit_hold - delta)
	if manual_gears:
		# The player's own shifts, with the clutch done for them: back to
		# first once stopped, never down into a gear past the redline.
		if gear > 1 and absf(speed) < 0.5:
			gear = 1
		if gear < 1:
			shift_request = 0
		elif shift_request != 0 and _shift_timer <= 0.0:
			if shift_request > 0 and gear < ratios.size():
				gear += 1
				_shift_timer = float(box["shift_time"])
			elif shift_request < 0 and gear > 1 and wheel_rpm * float(ratios[gear - 2]) * final < redline * 1.02:
				gear -= 1
				_shift_timer = float(box["shift_time"]) * 0.6
			shift_request = 0
	elif gear > 0 and _shift_timer <= 0.0:
		var next_rpm := wheel_rpm * (float(ratios[gear]) * final if gear < ratios.size() else 0.0)
		var low_rpm := wheel_rpm * (float(ratios[gear - 2]) * final if gear > 1 else 0.0)
		# Rolling, the box reads its output shaft, which turns with the driven
		# tyres, spinning or not: sideways on the limiter it goes up a gear
		# and the drift keeps its power, and it won't kick down or drop a
		# gear while the tyres are lit or were lately (LIT_HOLD: it'd only
		# hunt). Standing still it still holds first, for a burnout (SHAFT_KMH).
		var sideways := side > maxf(absf(speed) * SIDEWAYS_SHARE, SIDEWAYS_MIN)
		var shaft_rpm := turning_rpm if absf(speed) > SHAFT_KMH / 3.6 and (sideways or engine_rpm > redline * 0.9) else engine_rpm
		if turning_rpm > engine_rpm * 1.1 + 150.0 and _throttle > 0.5:
			_lit_hold = LIT_HOLD
		var lit := _lit_hold > 0.0 and _throttle > 0.5
		# The shift map: the lighter the foot, the sooner up (SHIFT_LIGHT of
		# the way from idle to the redline) and the later down; floored, up
		# at the redline and down below 45% of it. Lifted right off it holds
		# its gear (the engine, and an engine brake, holding the car back).
		# In 4L it holds its low gears too: 4L's own feathering (_feather)
		# isn't a light foot, and going up early there bogs it down.
		var foot := smoothstep(SHIFT_FOOT.x, SHIFT_FOOT.y, absf(_throttle))
		var light_up := lerpf(idle, redline, SHIFT_LIGHT)
		var up_rpm := lerpf(light_up, redline * 0.985, foot)
		var down_rpm := lerpf(maxf(idle * 1.4, light_up * SHIFT_DOWN), redline * 0.45, foot)
		if gear < ratios.size() and ((shaft_rpm > redline * 0.985 and (engine_rpm > redline * 0.985 or next_rpm > redline * SHAFT_UP_FLOOR)) or (_throttle > 0.5 and next_rpm > redline * 0.5
				and _torque_at(next_rpm) * float(ratios[gear]) >= _torque_at(engine_rpm) * float(ratios[gear - 1]))
				or (not lit and _throttle > 0.0 and drive_mode != "4L" and engine_rpm > up_rpm and next_rpm > idle * 1.5)):
			gear += 1
			_shift_timer = float(box["shift_time"])
		elif gear > 1 and _throttle > 0.9 and low_rpm < redline * 0.9 and not lit \
				and _torque_at(low_rpm) * float(ratios[gear - 2]) > _torque_at(engine_rpm) * float(ratios[gear - 1]) * 1.1:
			gear -= 1
			_shift_timer = float(box["shift_time"])
		elif gear > 1 and (not lit or absf(speed) <= SHAFT_KMH / 3.6) and shaft_rpm < down_rpm:
			var lower_rpm := wheel_rpm * float(ratios[gear - 2]) * final
			if lower_rpm < redline * 0.88:
				gear -= 1
				_shift_timer = float(box["shift_time"]) * 0.6
	# Pulling away the clutch slips, so the engine sits above idle.
	var launch := float(eng.get("launch_rpm", idle + 1800.0))
	if _handbrake and absf(speed) < HELD_KMH / 3.6:
		# Held on the handbrake (the back wheels), floored: the revs held up
		# on the clutch, as for a burnout. A front-driver spins its fronts
		# where it stands; a rear-driver fights its own brake.
		launch = maxf(launch, redline * HELD_REVS)
	var slip_rpm := lerpf(idle, launch, absf(_throttle))
	rpm = clampf(maxf(turning_rpm, slip_rpm), idle, redline + 200.0)
	if _shift_timer <= 0.0:
		# Clutch in: the engine's own turning weight, felt at the tyres
		# through the gear (the lower the gear, the more).
		_rot_mass = _engine_inertia * ratio * ratio * float(box["efficiency"]) / (wheel_radius * wheel_radius)
	if tool != null and driver != null:
		# The hydraulic pump runs off the engine: working the forks or the
		# deck brings the revs up, as a real operator's foot does.
		rpm = maxf(rpm, lerpf(idle, minf(redline * 0.75, idle * 2.2), tool.motion()))
	if _throttle == 0.0:
		# Lifting off: the engine holds the car back a little, and a diesel's
		# engine brake ("engine_brake") a lot, more the higher it's revving.
		var held := minf(absf(speed) * 40.0 * maxf(1.0, mass / 2500.0), _torque_at(rpm) * 0.15 * ratio / wheel_radius)
		if eng.has("engine_brake") and gear > 0 and _shift_timer <= 0.0:
			var jb: Dictionary = eng["engine_brake"]
			var kw := float(jb["kw"]) * smoothstep(float(jb["from_rpm"]), float(jb["full_rpm"]), rpm) * rpm / redline
			held += kw * 1000.0 / maxf(absf(speed), ENGINE_BRAKE_SLOW)
		return -signf(speed) * held
	if _shift_timer > 0.0 or turning_rpm > redline:
		return 0.0
	var throttle := absf(_throttle)
	if eng.has("governor_kmh") and _throttle > 0.0:
		# The speed limiter eases the throttle off over the last few km/h.
		throttle *= clampf((float(eng["governor_kmh"]) - speed * 3.6) / 3.0, 0.0, 1.0)
	if drive_mode == "4L" and _throttle > 0.0 and spec["transfer"].has("low_kmh"):
		# The makers' limit in low range, eased off the same way.
		throttle *= clampf((float(spec["transfer"]["low_kmh"]) - absf(speed) * 3.6) / 3.0, 0.0, 1.0)
	if power_factor < 1.0 and _throttle > 0.0:
		# Paint in the intake: less power, and a top speed cut by the same
		# share (power alone only takes off what the air drag gives back,
		# about a sixth), eased off over the last 1 m/s like the governor.
		throttle *= clampf((full_top_speed() * power_factor - speed) / 1.0, 0.0, 1.0)
	var torque := _torque_at(rpm) * throttle * power_factor
	if turning_rpm < slip_rpm:
		# Pulling away: the clutch let in on the engine's revs (or the torque
		# converter, in an automatic) gives more than the engine's steady
		# pull until the wheels catch up (LAUNCH_BITE).
		torque *= lerpf(LAUNCH_BITE, 1.0, turning_rpm / slip_rpm)
	return signf(_throttle) * torque * ratio * float(box["efficiency"]) / wheel_radius


var _full_top_speed := -1.0

## The fastest the vehicle goes flat out on the level, in m/s, worked out
## once from its own engine, gears, air drag and rolling resistance: the
## highest speed where the best gear still pushes harder than the air and
## the tyres hold it back.
func full_top_speed() -> float:
	if _full_top_speed >= 0.0:
		return _full_top_speed
	var eng: Dictionary = spec["engine"]
	var box: Dictionary = spec["gearbox"]
	var ratios: Array = box["ratios"]
	var redline := float(eng["redline_rpm"])
	var body_spec: Dictionary = spec["body"]
	var drag := float(body_spec["drag"])
	var roll := float(body_spec.get("rolling", 0.0))
	var top := 0.0
	var v := 0.5
	while v < 120.0:
		var best := 0.0
		for g in ratios:
			var ratio := float(g) * float(box["final"])
			var r := v / wheel_radius * 60.0 / TAU * ratio
			if r <= redline:
				best = maxf(best, _torque_at(r) * ratio * float(box["efficiency"]) / wheel_radius)
		if best >= drag * v * v + roll * v:
			top = v
		v += 0.25
	if eng.has("governor_kmh"):
		top = minf(top, float(eng["governor_kmh"]) / 3.6)
	if drive_mode == "4L" and spec["transfer"].has("low_kmh"):
		top = minf(top, float(spec["transfer"]["low_kmh"]) / 3.6)
	_full_top_speed = top
	return top


func _suspension_and_tyres(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var legs_down := towed_by == null
	var ex := coupled_rids()
	if ex != _ray_exclude:
		_ray_exclude = ex
		_ray.exclude = ex # (copied into the query: only when it changes)
	if not _limited:
		_limit_springs(delta)
	# The tyre rests on the highest thing under its tread (WheelProbe).
	if _p_mounts.size() != _n:
		_p_mounts = PackedVector3Array(_mounts)
		_p_half = PackedFloat64Array(_half_tread)
		_p_reach = PackedFloat64Array()
		_p_skip = PackedByteArray()
		_p_skip.resize(_n)
		_has_legs = false
		for i in _n:
			_p_reach.append(_travel_of[i] * 2.0 + _radius[i])
			_has_legs = _has_legs or _is_leg[i]
	if _has_legs:
		for i in _n:
			_p_skip[i] = 1 if _is_leg[i] and not legs_down else 0
	var found := WheelProbe.probe(space, _ray, global_transform, _p_mounts, _p_half, _p_reach, _p_skip)
	if native_physics:
		if _native == null:
			_native = ClassDB.instantiate("TcaCar")
			_native.call("bind", self, GroundMap.KINDS)
		if CarParity.on:
			CarParity.step(self, delta, found, legs_down)
		else:
			_native.call("step", delta, found, legs_down)
		_show_revs()
		return
	_springs_and_tyres_gd(delta, found, legs_down)
	_show_revs()


## The revs you see and hear (`shown_rpm`: the dials, the HUD's rev strip,
## CarAudio), worked out from the engine's after each physics step, which
## the native TcaCar and the GDScript take the same way and this leaves
## alone. Between gears the clutch is in and the engine's free: on the way
## up the revs fall to the new gear's over the shift instead of at once,
## and on the way down they blip up to meet it (the throttle blipped for
## you). Also whether it's on the limiter (at_limiter).
func _show_revs() -> void:
	if spec.get("engine") == null or rpm <= 0.0:
		shown_rpm = rpm
		_limiting = false
		_shown_gear = gear
		return
	if gear != _shown_gear:
		if gear > 0 and _shown_gear > 0 and _shift_timer > 0.0:
			_shift_from = shown_rpm
			_shift_len = _shift_timer
		else:
			_shift_len = 0.0
		_shown_gear = gear
	var redline := float(spec["engine"]["redline_rpm"])
	_limiting = driver != null and _throttle > 0.3 and gear > 0 and _shift_timer <= 0.0 and rpm >= redline * 0.995
	shown_rpm = rpm
	if _shift_timer > 0.0 and _shift_len > 0.0:
		var left := clampf(_shift_timer / _shift_len, 0.0, 1.0)
		shown_rpm = lerpf(rpm, _shift_from, left * left if _shift_from > rpm else pow(left, 4.0))


## What happens to the forces worked out below: applied (null), or, while
## CarParity compares this with the native version, kept in this list.
var _forces_out: Variant = null


func _push(f: Vector3, at: Vector3) -> void:
	if _forces_out == null:
		apply_force(f, at)
	else:
		(_forces_out as Array).append(["force", f, at])


func _push_on(on: RigidBody3D, f: Vector3, at: Vector3) -> void:
	if _forces_out == null:
		on.apply_force(f, at)
	else:
		(_forces_out as Array).append(["on", f, at, on])


func _push_central(f: Vector3) -> void:
	if _forces_out == null:
		apply_central_force(f)
	else:
		(_forces_out as Array).append(["central", f])


## A tyre's grip across the road peaks and then lets go a little: past
## FALLOFF_FROM times the slip it takes to reach its grip, it gives up to
## this share of it back by FALLOFF_TO (a road car's peaks at about 7
## degrees of slip and is down by 20). That drop is what you feel as the
## tyres breaking loose, and catch (docs/feel.md, "The tyres"). A model's
## "tyres" can set its own "falloff". The same in TcaCar.
const TYRE_FALLOFF := 0.15
const FALLOFF_FROM := 2.0
const FALLOFF_TO := 5.0
## The drop comes in between these speeds (km/h, the tyre's over the
## ground): at a crawl a tyre shoved sideways scrubs and holds as it did,
## so parking, nudging and a tow truck lining up (tools/traffic_check.gd
## "tow") are as they were.
const FALLOFF_KMH := Vector2(10.0, 30.0)
## A tyre's `_slide` (0 up to three quarters of its grip, then a fifth for
## every more of the slip it took to get there) where its grip peaks, with
## the fall-off above: about 2.4 times the slip to the knee. What the
## squeal (CarAudio) and the rumble (DriveRumble) build to and go past.
const SLIDE_AT_PEAK := 0.28

## The springs, the engine's push, the brakes and the tyres, with the road
## under each wheel found (`found`, WheelProbe). The native TcaCar.step
## does the same (and must match: CarParity, tools/native_check.gd).
func _springs_and_tyres_gd(delta: float, found: Array, legs_down: bool) -> void:
	var basis := global_basis
	var up := basis.y
	var fwd := -basis.z
	var com := global_transform * center_of_mass
	var tyres: Dictionary = spec["tyres"]
	var brakes: Dictionary = spec["brakes"]
	var falloff := float(tyres.get("falloff", TYRE_FALLOFF))
	var body_spec: Dictionary = spec["body"]
	# --- springs: find the road under each wheel -------------------------------
	wheels_down = 0
	var punch := 0.0
	for i in _n:
		_hits[i] = null
		_loads[i] = 0.0
		if _is_leg[i] and not legs_down:
			_anchor[i] = null
			_compress[i] = 0.0
			_wheel_drop[i] = 0.0
			continue
		var travel := _travel_of[i]
		var r := _radius[i]
		var from := global_transform * _mounts[i]
		var hit: Dictionary = found[i] if found[i] != null else {}
		if hit.is_empty():
			_anchor[i] = null
			_compress[i] = 0.0
			_ground_y[i] = NAN
			_wheel_drop[i] = move_toward(_wheel_drop[i], travel * 2.0, delta * 3.0)
			continue
		if not _is_leg[i]:
			wheels_down += 1
		_kind[i] = GroundMap.kind_of_hit(hit)
		# Rolling up or off a step takes the tyre a moment, quicker the
		# faster it's rolling; at a standstill it settles over a fraction of
		# a second instead of hopping between the two heights. (Not on a
		# vehicle's deck, which moves: there it's where the deck is.)
		var hit_y: float = (hit["position"] as Vector3).y
		if _kind[i] != GroundMap.PAVED:
			# Uneven ground (the same bumps every time), and a sunk tyre
			# sits that much lower.
			var hp: Vector3 = hit["position"]
			var gk: Dictionary = GroundMap.KINDS[_kind[i]]
			hit_y += float(gk["bump"]) * GroundMap.bump_at(_kind[i], hp.x, hp.z) - _sink[i]
		if is_nan(_ground_y[i]) or up.y < 0.5 or hit["collider"] is RigidBody3D:
			_ground_y[i] = hit_y
		else:
			var pv := linear_velocity + angular_velocity.cross(from - com)
			var rate := 0.3 + 2.5 * Vector2(pv.x, pv.z).length()
			_ground_y[i] = move_toward(_ground_y[i], hit_y, rate * delta)
		var dist := (from.y - _ground_y[i]) / up.y - r
		var x := clampf(travel * 2.0 - dist, 0.0, travel * 2.0) # compression from full droop
		var x_vel := (x - _compress[i]) / delta
		if not _is_leg[i]:
			punch = maxf(punch, x_vel)
		_compress[i] = x
		_wheel_drop[i] = travel * 2.0 - x
		# Preloaded so the car sits mid-travel at rest; a stiff bump stop at the top.
		var f := _static_load[i] + _k_of[i] * (x - travel) + _c_of[i] * x_vel
		if x > travel * 1.85:
			f += _bump_k[i] * (x - travel * 1.85)
		_hits[i] = hit
		_loads[i] = maxf(f, 0.0)
	# (Not in the first moments, while the car is still settling onto the road.)
	if punch > 1.2 and _age > 1.0 and _forces_out == null:
		bumped.emit(punch)
		_jolt_camera(clampf((punch - 1.0) / 6.0, 0.05, 0.4))
	# Anti-roll bars: share load across each axle against the lean.
	for axle in range(0, _n, 2):
		if _is_leg[axle]:
			continue
		if _hits[axle] != null and _hits[axle + 1] != null:
			var ar := (_compress[axle] - _compress[axle + 1]) * _k_of[axle] * _anti_roll
			_loads[axle] = maxf(0.0, _loads[axle] + ar)
			_loads[axle + 1] = maxf(0.0, _loads[axle + 1] - ar)

	# --- the engine's push and the brakes ------------------------------------------
	# (How fast it's sliding across itself: the automatic reads the tyres sideways.)
	var drive := _drive_force(delta, absf(linear_velocity.dot(basis.x)))
	_held_back = float(body_spec["drag"]) * speed * speed + float(body_spec["rolling"]) * absf(speed)
	var downforce := float(body_spec["downforce"]) * speed * speed
	var resist := _soft_ground(delta, tyres)

	# --- tyres -------------------------------------------------------------------------
	for i in _n:
		_slide[i] = 0.0
		if _hits[i] == null:
			continue
		var hit: Dictionary = _hits[i]
		var n: Vector3 = hit["normal"]
		var p: Vector3 = hit["position"]
		var load := float(_loads[i]) + downforce * 0.25
		var on := hit["collider"] as RigidBody3D # standing on another vehicle
		# Suspension pushes the body up along its own up.
		var total := up * float(_loads[i])
		# Which way this wheel points, flat on the road.
		var heading := fwd
		if _steer_factor[i] != 0.0:
			heading = fwd.rotated(up, steer_angle * _steer_factor[i])
		var w_fwd := (heading - n * heading.dot(n)).normalized()
		var w_side := w_fwd.cross(n).normalized() # to the right
		var v := linear_velocity + angular_velocity.cross(p - com)
		if on != null:
			# Grip is against the deck, which may be moving.
			v -= PhysicsServer3D.body_get_direct_state(on.get_rid()).get_velocity_at_local_position(p - on.global_position)
		var vl := v.dot(w_fwd)
		var vs := v.dot(w_side)
		var fx := 0.0
		var fy := 0.0
		var rear := not _is_front[i]
		var mu := 0.7 if _is_leg[i] else float(tyres["grip"]) * (float(tyres["rear_grip"]) if rear else 1.0) * grip_factor
		mu *= _ground_grip(i)
		var b := 0.0
		if not _is_leg[i]:
			if rear and _handbrake:
				# A locked tyre slides with less grip (what swings the back
				# round in a handbrake turn); at a crawl it holds with all of
				# it, so floored on the handbrake a front-driver stays put
				# and spins its fronts.
				mu *= lerpf(1.0, float(brakes["handbrake_rear_grip"]), smoothstep(HELD_KMH * 0.3, HELD_KMH, absf(vl) * 3.6))
			var cap := mu * load
			# Along the road: engine and brakes, no more than the tyre can grip.
			fx = drive * _drive_share[i]
			var soft := float(GroundMap.KINDS[_kind[i]]["soft"])
			var stiff := float(tyres["stiffness"]) * 0.5 * (float(tyres["rear_stiffness"]) if rear else 1.0) * _stiff_mul[i]
			var slip := atan2(vs, maxf(absf(vl), 2.0))
			if _drive_share[i] > 0.0:
				# What the tyre has left to push with once it's cornering
				# (the grip is shared both ways): in a hard corner the power
				# breaks a driven tyre loose much sooner.
				var cornering := cap * absf(tanh(stiff * slip / maxf(cap, 1.0)))
				var room := sqrt(maxf(cap * cap - cornering * cornering, pow(SPIN_ROOM * cap, 2.0)))
				# (On soft ground SPIN_LOSS is what a spinning tyre loses instead.)
				var slid := room * lerpf(SPIN_KEEP, 1.0, soft) * (1.0 - SPIN_LOSS * soft)
				if _wheel_spin[i] > SPIN_FROM:
					# Spinning: as much pushes along as the tread is sliding along.
					var along := _wheel_spin[i] / sqrt(_wheel_spin[i] * _wheel_spin[i] + vs * vs)
					slid = lerpf(maxf(slid, cap * SPIN_KEEP * along), slid, soft)
				fx = _wheel_push(i, fx, room, slid, lerpf(SPIN_STILL, 1.0, soft), delta)
			b = _brake * float(brakes["force"]) * _brake_share[i]
			if rear and _handbrake:
				b = maxf(b, cap * 0.9)
			elif _abs:
				# Anti-lock brakes: never more than the tyre can take.
				b = minf(b, cap * 0.92)
			# Brakes stop the wheel, never push it backwards.
			fx -= signf(vl) * minf(b, absf(vl) * _grip_m[i] / delta)
			# Pushed past its grip (a locked wheel), or a driven one spinning.
			var spinning := absf(fx) > cap
			var asked := absf(fx) / maxf(cap, 1.0)
			if _wheel_spin[i] > SPIN_FROM and _drive_share[i] > 0.0:
				spinning = true
				asked = maxf(asked, 1.0 + _wheel_spin[i] / 3.0)
			if spinning:
				# A tyre spinning in mud packs its tread and polishes the
				# rut: it pushes less than one just gripping.
				cap *= 1.0 - SPIN_LOSS * soft
			fx = clampf(fx, -cap, cap)
			# Soft ground: pushing through it, and up out of the rut.
			fx -= signf(vl) * minf(resist[i], absf(vl) * _grip_m[i] / delta)
			_dig(i, spinning, asked, load, vl, delta)
			# Across the road: the tyre's grip builds with how far it's slipping
			# sideways up to what the road allows, then lets go a little past
			# that (TYRE_FALLOFF): the limit you feel and catch.
			var side_cap := sqrt(maxf(cap * cap - fx * fx, pow(float(tyres["spin_grip"]) * cap, 2.0)))
			if spinning:
				var spin_cap := float(tyres["spin_grip"]) * cap * 1.6
				if _wheel_spin[i] > SPIN_FROM and _drive_share[i] > 0.0:
					# Spinning: as much holds across as the tread is sliding across.
					var across := absf(vs) / sqrt(_wheel_spin[i] * _wheel_spin[i] + vs * vs)
					spin_cap = lerpf(clampf(cap * SPIN_KEEP * across, float(tyres["spin_grip"]) * cap * SPIN_SIDE_FLOOR, spin_cap), spin_cap, soft)
				side_cap = minf(side_cap, spin_cap)
			var over := stiff * slip / maxf(side_cap, 1.0)
			var gone := falloff * smoothstep(FALLOFF_FROM, FALLOFF_TO, absf(over)) * smoothstep(FALLOFF_KMH.x, FALLOFF_KMH.y, v.length() * 3.6)
			fy = -side_cap * tanh(over) * (1.0 - gone)
			# Nearly stopped, a tyre doesn't creep sideways: it simply holds,
			# up to its grip.
			var crawl := 1.0 - smoothstep(0.5, 3.0, absf(vl))
			var hold := clampf(-vs * _grip_m[i] / delta * 0.5, -side_cap, side_cap)
			fy = lerpf(fy, hold, crawl)
			# How hard this tyre is sliding, for the squeal: pushed past what it
			# can hold sideways, spinning under power, locked under the brakes.
			var moving := smoothstep(1.0, 4.0, v.length())
			var slide := clampf((absf(stiff * slip) / maxf(side_cap, 1.0) - 1.0) * 0.2, 0.0, 1.0)
			if spinning:
				slide = maxf(slide, clampf((asked - 1.0) * 1.5, 0.0, 1.0))
			if rear and _handbrake and absf(vl) > 2.0:
				slide = maxf(slide, 0.6)
			_slide[i] = slide * maxf(moving, 0.6 if spinning else 0.0)
			skid = maxf(skid, _slide[i])
		# Stopped, the tyre (or a landing leg's foot) sticks where it is, in
		# the frame of what it stands on: sideways always, and along the road
		# too while the brakes are on. A stiff spring back to that spot, up to
		# its grip; pushed past that, the spot slides along with it.
		var stopped := absf(vl) < 0.3 and absf(vs) < 0.3
		if not stopped:
			_anchor[i] = null
		elif _anchor[i] == null or _anchor_on[i] != hit["collider"]:
			_anchor_on[i] = hit["collider"]
			_anchor[i] = (hit["collider"] as Node3D).global_transform.affine_inverse() * p
		if _anchor[i] != null:
			var along := _is_leg[i] or (b > 0.0 and absf(_throttle) < 0.05)
			var cap_hold := mu * load
			var w := TAU * 1.5
			var gm := _grip_m[i]
			var stuck := (_anchor_on[i] as Node3D).global_transform * (_anchor[i] as Vector3)
			var err := stuck - p
			err -= n * err.dot(n)
			var v_flat := w_fwd * vl + w_side * vs
			if not along:
				# Free to roll: only the sideways part holds.
				err -= w_fwd * err.dot(w_fwd)
				v_flat = w_side * vs
			var f := err * gm * w * w - v_flat * 2.0 * gm * w
			if f.length() > cap_hold:
				f = f.normalized() * cap_hold
				var reach := cap_hold / (gm * w * w)
				if err.length() > reach:
					_anchor[i] = (_anchor_on[i] as Node3D).global_transform.affine_inverse() * (p + err.normalized() * reach)
			fy = f.dot(w_side)
			if along:
				fx = f.dot(w_fwd)
		elif _is_leg[i]:
			# A leg's foot dragged along: plain sliding friction.
			var flat := w_fwd * vl + w_side * vs
			if flat.length() > 0.001:
				var fr := -flat.normalized() * mu * load
				fx = fr.dot(w_fwd)
				fy = fr.dot(w_side)
		total += w_fwd * fx + w_side * fy
		_push(total, p - global_position)
		if on != null and not on.freeze:
			# What pushes the wheel pushes the deck back.
			_push_on(on, -total, p - on.global_position)

	# The driven tyres turn together (a limited-slip axle, and a four-by-
	# four's centre coupling): both light up in a burnout, power in a
	# corner breaks the loaded outside one loose too, not just the light
	# inside one, and one end of a four-by-four can't run away in the mud
	# while the other grips.
	var together := _driven_spin()
	for i in _n:
		if _drive_share[i] > 0.0:
			_wheel_spin[i] = together

	if _forces_out == null:
		_tyre_fx()
	if resist[_n] > 0.0:
		# The underside dragging through the mud.
		var flat := linear_velocity - up * linear_velocity.dot(up)
		var vf := flat.length()
		if vf > 0.001:
			_push_central(-flat / vf * minf(resist[_n], vf * mass / delta * 0.5))

	# --- air and rolling resistance, at the middle of the car ------------------------
	var air := -linear_velocity * linear_velocity.length() * float(body_spec["drag"])
	var rolling := Vector3.ZERO
	if wheels_down > 0:
		rolling = -fwd * speed * float(body_spec["rolling"])
	_push_central(air + rolling)
	if wheels_down > 0 and downforce > 0.0:
		_push_central(-up * downforce)


## The soft ground's hold on each tyre this step (N, index i), and on the
## underside (index _n), and what the car reports about the ground.
func _soft_ground(delta: float, tyres: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_n + 1)
	var total := 0.0
	var push := 0.0 # what the driven wheels could push with
	var most := 0.0
	ground = GroundMap.PAVED
	ground_soft = 0.0
	var sunk := 0.0
	var down := 0
	var v := absf(speed)
	var powered := absf(_throttle) > 0.05
	for i in _n:
		if _hits[i] == null or _is_leg[i]:
			continue
		var gk: Dictionary = GroundMap.KINDS[_kind[i]]
		var load := _loads[i]
		if load > most:
			most = load
			ground = _kind[i]
		ground_soft = maxf(ground_soft, float(gk["soft"]))
		sunk += _sink[i]
		down += 1
		var r := float(gk["rolling"]) + float(gk["churn"]) * v + SINK_DRAG * _sink[i] / _radius[i]
		if not powered:
			# Dug in and pulled from outside: the mud holds it until it breaks out.
			r += STUCK_HOLD * float(gk["soft"]) * clampf(_sink[i] / _radius[i], 0.0, 0.5) * (1.0 - smoothstep(0.05, 0.6, v))
		out[i] = load * r
		total += out[i]
		if _drive_share[i] > 0.0:
			# (what it pushes with spinning, which is less: see the tyres)
			push += load * float(tyres["grip"]) * _ground_grip(i) * (1.0 - SPIN_LOSS * float(gk["soft"]))
	if down > 0:
		# Sunk past the underside: the floor drags in the mud too.
		var over := sunk / down - (_belly - 0.04)
		if over > 0.0:
			out[_n] = mass * 9.81 * 0.3 * clampf(over / 0.06, 0.0, 1.0)
			total += out[_n]
	# At a crawl, never more than the driven wheels can push against, so
	# a car is never stuck for good (bogged down to walking pace, though).
	# Only while its own engine's pushing: dead, or pulled by a strap or a
	# winch, a car dug in holds with all of it (what makes a recovery one).
	var lim := CRAWL_RESERVE * push
	if total > lim and push > 0.0 and powered:
		var keep := lerpf(lim / total, 1.0, smoothstep(0.8, 1.8, v))
		for i in _n + 1:
			out[i] *= keep
	bogged = clampf(total / maxf(push, 1.0), 0.0, 1.0) * ground_soft if absf(_throttle) > 0.1 else 0.0
	# Mud on the body: thrown up off soft ground, worn off on pavement.
	if ground_soft > 0.0 and down > 0:
		var spin := 0.0
		for i in _n:
			spin = maxf(spin, _wheel_spin[i])
		dirt = minf(1.0, dirt + delta * ground_soft * ground_soft * (v * 0.004 + spin * 0.01))
		dirt_colour = GroundMap.KINDS[ground]["mud"]
	elif down > 0:
		dirt = maxf(0.0, dirt - delta * v * 0.00015)
	return out


## How far tyre i sinks in: it settles to its depth for the load, digs in
## while it spins, and comes up again as it rolls onto fresh ground.
func _dig(i: int, spinning: bool, asked: float, load: float, vl: float, delta: float) -> void:
	var gk: Dictionary = GroundMap.KINDS[_kind[i]]
	var moved := absf(vl) * delta
	if _drive_share[i] <= 0.0:
		# (A driven tyre's spin is its own: _wheel_push.)
		var spin_v := clampf(asked - 1.0, 0.0, 2.0) * 3.0 if spinning else 0.0
		_wheel_spin[i] = move_toward(_wheel_spin[i], spin_v, delta * 20.0)
	if float(gk["sink"]) <= 0.0:
		_sink[i] = move_toward(_sink[i], 0.0, delta * 0.3 + moved * 0.5)
		return
	# Wide, tall tyres sit on top; a heavily loaded one sinks deeper.
	var float_f := sqrt(0.31 / _radius[i]) * sqrt(0.105 / maxf(_half_tread[i], 0.05))
	var settle := float(gk["sink"]) * clampf(load / maxf(_static_load[i], 1.0), 0.0, 2.0) * float_f
	var deepest := minf(settle + float(gk["dig"]) * float_f, _belly + 0.04)
	if spinning:
		_sink[i] = minf(deepest, _sink[i] + DIG_RATE * clampf(asked - 1.0, 0.0, 2.0) * 0.5 * delta)
	elif _sink[i] > settle:
		_sink[i] = move_toward(_sink[i], settle, moved * CLIMB_OUT)
	else:
		_sink[i] = move_toward(_sink[i], settle, delta * 0.2)


func _animate(delta: float) -> void:
	for i in _n:
		var w := _wheels[i]
		var m := _mounts[i]
		w.position = Vector3(m.x, m.y - _wheel_drop[i], m.z)
		w.rotation.y = steer_angle * _steer_factor[i]
		_spin[i] -= (speed + _wheel_spin[i] * signf(_throttle)) * delta / _radius[i]
		_wheel_meshes[i].rotation.x = _spin[i]
	if steering_wheel != null:
		var turn := steer_angle / deg_to_rad(maxf(1.0, max_steer_degrees)) * CarBuilder.STEER_WHEEL_TURN
		steering_wheel.basis = _steer_rest * Basis(Vector3.BACK, turn)
