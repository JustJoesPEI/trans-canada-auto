class_name TowLine
extends Node3D
## A line between a vehicle and something else: a winch cable, a tow
## strap. One end is on the vehicle that owns it (a point in its frame,
## which can move, as a tow truck's deck does); the other is on another
## body (a car, a load) or on something fixed (a tree, a post, a pole).
##
## A line only pulls: slack, it does nothing; stretched, it pulls both ends
## together, as hard as it's stretched. Steel cable (CABLE_K) is stiff and
## damped so it doesn't twang; a winch can reel it in, up to what its motor
## can pull (it stalls past `max_force`), or pay it out.
##
## A strap is a kinetic recovery strap: nylon that stretches about a fifth
## of its length at its working load (STRAP_STRETCH: stiffer the shorter it
## is) and gives most of that back (STRAP_DAMPING, lightly damped), so a
## run at it from slack stores the truck's momentum and snatches the stuck
## car out instead of just pulling. It has a fixed length: you pull by
## driving away. Hit it too hard (past `break_force`) and it lets go with
## a bang (`snapped`).
##
## A winch's line can be walked out by hand (WinchHand): `other` is then
## the person carrying the hook, the drum free-spools (`carried`: it pays
## out as they walk, never pulls), up to the cable's length (`cable`).
##
## Through a snatch block (`return_local`, a second point on `car`): the
## line runs from the winch out to a pulley on what it's hooked to and back
## to the vehicle, so what it pulls gets twice the line's pull, at half the
## speed, and the vehicle takes it twice over too, where both legs are
## fixed.
##
## Drawn as one thin cylinder stretched from end to end, a second for the
## block's return leg (one shared material per kind of line).

const CABLE_K := 160000.0 ## N per metre of stretch: steel cable
## A recovery strap's stiffness times its length (N): 60 kN stretches it a
## fifth (33 kN a metre for the 9 m one, 20 for the 15 m).
const STRAP_STRETCH := 300000.0
## Of critical: a strap gives back most of what it's stretched by.
const STRAP_DAMPING := 0.12
const CABLE_DAMPING := 0.7
## A strap breaks past this (N), held for STRAP_BREAK_TIME: the 9 m one
## every vehicle carries is a light one (a pickup hitting the end of the
## slack at 55 km/h with a car dug in a field on the other end); Maple
## Tire's 15 m recovery strap is rated higher (LONG_STRAP_BREAK).
const STRAP_BREAK := 55000.0
const LONG_STRAP_BREAK := 90000.0
const STRAP_BREAK_TIME := 0.05

## It broke (a strap pulled past break_force). Whoever owns it drops it.
signal snapped

var car: RigidBody3D ## the vehicle it's on
var a_local := Vector3.ZERO ## its end on `car`, in car's frame
var other: CollisionObject3D ## what it's hooked to
var b_local := Vector3.ZERO ## the hook, in other's frame
var length := 1.0 ## m, slack up to here
var stiffness := CABLE_K
var damping := CABLE_DAMPING
## Past this (N) for STRAP_BREAK_TIME it breaks (INF: never, a cable stalls
## its winch instead).
var break_force := INF
var broken := false
var _over := 0.0
## What it can pull before the winch stalls (or, for a strap, before it
## stops stretching any harder).
var max_force := 55000.0
## Reeling in and paying out (m/s); 0 for a strap.
var reel_speed := 0.0
var payout_speed := 1.2
## -1 paying out .. 1 reeling in, set by whoever works it.
var lever := 0.0
var tension := 0.0
## Tension steadied for a gauge (N).
var shown_tension := 0.0
## Reeling now (m/s of cable, + in), eased, for the winch's sound.
var reel_rate := 0.0
var stalled := false

var is_strap := false
## Walked out by hand: free-spooling, never pulling (WinchHand).
var carried := false
## How much cable the drum holds (m): how far it can be walked out.
var cable := 30.0
## Through a snatch block: the line's return leg is fixed here on `car` (its
## frame); INF for a single line.
var return_local := Vector3.INF
var _mesh: MeshInstance3D
var _mesh2: MeshInstance3D
var _block: MeshInstance3D
static var _materials := {}


## Hooks `owner_car` at `a` (in its frame) to `to` at world point `at`,
## with the slack taken up.
static func make(owner_car: RigidBody3D, a: Vector3, to: CollisionObject3D, at: Vector3, strap := false) -> TowLine:
	var l := TowLine.new()
	l.name = "TowLine"
	l.car = owner_car
	l.a_local = a
	l.other = to
	l.b_local = to.global_transform.affine_inverse() * at
	l.length = (owner_car.global_transform * a).distance_to(at) + 0.05
	if strap:
		l.make_strap(l.length)
	owner_car.add_child(l)
	return l


## Makes this a recovery strap `strap_length` metres long.
func make_strap(strap_length: float) -> void:
	length = strap_length
	stiffness = STRAP_STRETCH / maxf(strap_length, 1.0)
	damping = STRAP_DAMPING
	max_force = INF
	break_force = STRAP_BREAK if strap_length < 12.0 else LONG_STRAP_BREAK
	is_strap = true


func _ready() -> void:
	top_level = true
	_mesh = MeshInstance3D.new()
	var strap := is_strap
	var key := "strap" if strap else "cable"
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		if strap:
			m.albedo_color = Color(0.85, 0.55, 0.08) # bright recovery-strap orange
			m.roughness = 0.9
		else:
			m.albedo_color = Color(0.18, 0.18, 0.19)
			m.metallic = 0.6
			m.roughness = 0.4
		_materials[key] = m
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025 if strap else 0.012
	cyl.bottom_radius = cyl.top_radius
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.rings = 1
	cyl.material = _materials[key]
	_mesh.mesh = cyl
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.visible = false
	add_child(_mesh)
	_mesh2 = MeshInstance3D.new()
	_mesh2.mesh = cyl
	_mesh2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh2.visible = false
	add_child(_mesh2)
	# The snatch block: a steel pulley the size of a fist and a half.
	var pulley := CylinderMesh.new()
	pulley.top_radius = 0.09
	pulley.bottom_radius = 0.09
	pulley.height = 0.07
	pulley.radial_segments = 10
	pulley.rings = 1
	pulley.material = _materials[key]
	_block = MeshInstance3D.new()
	_block.mesh = pulley
	_block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_block.visible = false
	add_child(_block)


func a_point() -> Vector3:
	return car.global_transform * a_local


func b_point() -> Vector3:
	return other.global_transform * b_local


## True while both ends are still there.
func valid() -> bool:
	return not broken and is_instance_valid(other) and other.is_inside_tree() and is_instance_valid(car)


## Each physics step, from the vehicle: reel, then pull.
func physics(delta: float) -> void:
	if not valid():
		tension = 0.0
		return
	if other is Car:
		(other as Car).keep_awake() # (a resting car is frozen: nothing to pull)
	var a := a_point()
	var b := b_point()
	var span := b - a
	var d := span.length()
	var dir := span / maxf(d, 0.001) # from this end toward the hook
	# Through a block: the return leg, from the block back to the vehicle.
	var doubled := return_local != Vector3.INF
	var c_pt := car.global_transform * return_local if doubled else Vector3.ZERO
	var span2 := c_pt - b
	var d2 := span2.length() if doubled else 0.0
	var dir2 := span2 / maxf(d2, 0.001) # from the block back toward the vehicle
	var total := d + d2
	if carried:
		# Walked out: the drum free-spools as they go, up to the cable.
		length = clampf(maxf(length, total + 0.3), 0.5, cable)
		reel_rate = 0.0
		tension = 0.0
		shown_tension = 0.0
		return
	var want := lever * (reel_speed if lever > 0.0 else payout_speed)
	var full := maxf(reel_speed, 0.1)
	reel_rate = VehicleTool.ease_rate(reel_rate, want, full, delta)
	if reel_rate < 0.0:
		length = minf(cable, length + -reel_rate * delta)
	var body := other as RigidBody3D
	var v_b := Vector3.ZERO
	var m := car.mass
	if body != null:
		v_b = body.linear_velocity + body.angular_velocity.cross(b - body.global_transform * body.center_of_mass)
		m = body.mass * car.mass / (body.mass + car.mass)
	var state := PhysicsServer3D.body_get_direct_state(car.get_rid())
	var stretch_rate := (v_b - state.get_velocity_at_local_position(a - car.global_position)).dot(dir)
	if doubled:
		stretch_rate += (state.get_velocity_at_local_position(c_pt - car.global_position) - v_b).dot(dir2)
		m *= 0.25 # (the body's moved twice as far along the line per metre: a quarter the mass as it feels)
	var c := 2.0 * damping * sqrt(stiffness * m)
	tension = 0.0
	if total > length:
		tension = maxf(0.0, stiffness * (total - length) + c * stretch_rate)
	if reel_rate > 0.0 and tension < max_force * 0.95:
		length = maxf(0.5, length - reel_rate * delta)
	stalled = false
	if tension > break_force:
		_over += delta
		if _over >= STRAP_BREAK_TIME:
			broken = true
			tension = 0.0
			snapped.emit()
			return
	else:
		_over = 0.0
	if tension > max_force:
		# The winch stalls (the drum slips rather than pull harder); a
		# strap at full stretch.
		tension = max_force
		stalled = reel_speed > 0.0
		length = maxf(length, total - max_force / stiffness)
	shown_tension = lerpf(shown_tension, tension, 1.0 - exp(-delta / 0.4))
	if tension > 0.0:
		var on_b := -dir * tension
		if doubled:
			on_b += dir2 * tension
			car.apply_force(-dir2 * tension, c_pt - car.global_position)
		if body != null and not Car.held(body):
			body.apply_force(on_b, b - body.global_position)
		car.apply_force(dir * tension, a - car.global_position)


## The pull on what it's hooked to (N): twice the line's through a block.
func pull() -> float:
	return shown_tension * (2.0 if return_local != Vector3.INF else 1.0)


func _process(_delta: float) -> void:
	if not valid():
		_mesh.visible = false
		_mesh2.visible = false
		_block.visible = false
		return
	var a := a_point()
	var b := b_point()
	var doubled := return_local != Vector3.INF
	var c_pt := car.global_transform * return_local if doubled else b
	var total := a.distance_to(b) + (c_pt.distance_to(b) if doubled else 0.0)
	# Slack, it sags a little: drawn a touch below the straight line.
	var sag := clampf((length - total) * 0.3, 0.0, 0.6)
	_leg(_mesh, a, b, sag)
	_leg(_mesh2, b, c_pt, sag if doubled else -1.0)
	_block.visible = doubled
	if doubled:
		_block.global_position = b
		_block.reset_physics_interpolation()


## One leg of the line drawn from `p` to `q`, sagging `sag` (< 0: hidden).
func _leg(mi: MeshInstance3D, p: Vector3, q: Vector3, sag: float) -> void:
	var span := q - p
	var l := span.length()
	if sag < 0.0 or l < 0.01:
		mi.visible = false
		return
	mi.visible = true
	var y := span / l
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x, y * l, z), (p + q) * 0.5 - Vector3.UP * sag)


## The name of what it's hooked to, for the HUD.
func other_name() -> String:
	if other is Car:
		return (other as Car).display_name()
	if other is Cargo:
		return (other as Cargo).display_name()
	return str(other.get_meta("anchor_name", "anchor")) if other != null else ""
