class_name DriverHead
extends RefCounted
## The driver's head in the driver's-seat view (CameraRig._process_cockpit):
## what makes the seat feel like a seat, done the way the driving games
## people rate do it (sims' "head movement" and "lock to horizon", the
## first-person mods people add to open-world games for want of them).
##
##   lean      the head is on a spring, not bolted to the car: it sways out
##             in a corner, nods forward braking and sinks back pulling
##             away, a few centimetres, one overshoot, settled.
##   horizon   the car rocks and pitches; the head keeps the world steadier
##             than the car does (a share of the quick tilt left out), so
##             the car moves under you. A steady grade or camber is
##             followed in full: only the quick part is steadied.
##   turn-in   the eyes go into a turn ahead of the car, a few degrees,
##             from how fast it's turning; not backing up, not while you're
##             looking round yourself.
##   neck      looking round turns the head on the neck, behind and below
##             the eyes, so the eyes move as well (the pillars slide past).
##             Looking back over the right shoulder leans across the car.
##   seat      kerbs, potholes and landings come up through the seat: each
##             spring pushed in fast kicks a stiff little spring of its own
##             (up, and the nose or a side, by which wheel), and rough
##             ground hums.
##
## All of it is scaled by SeatSettings.head (0 is bolted to the car). It
## reads only what the car works out anyway (Car._sway_accel, _compress,
## _kind, yaw_rate): nothing of its own per physics step.

## Lean: metres per g, sideways, along and up (car space), and the spring.
const LEAN_SIDE := 0.024
const LEAN_ALONG := 0.034
const LEAN_UP := 0.018
const LEAN_MAX := 0.06
const LEAN_HZ := 1.9
const LEAN_DAMPING := 0.55
const ACCEL_TIME := 0.05 ## s the car's acceleration is smoothed over (a step's dv is noisy)
## Horizon: the share of the quick tilt left out, and how slow "quick" is.
const HORIZON := 0.55
const HORIZON_TIME := 0.4
## Turn-in: seconds of the turn looked ahead, most radians, and how soon.
const TURN_AHEAD := 0.3
const TURN_MAX := 0.2
const TURN_TIME := 0.3
## Neck: the eyes from the pivot the head turns on (up, forward; less
## forward than a real head's 9 cm, as the eyes sit a little back:
## Car.eye_point).
const NECK := Vector3(0.0, 0.07, -0.05)
const LOOK_BACK_LEAN := 0.12 ## m across the car, looking back over the right shoulder
## Seat: a spring pushed in faster than this (m/s) comes through; how much
## of it does (m/s of head per m/s of spring), the head's own spring, and
## the hum of rough ground (m at fully rough, at speed).
const BUMP_FROM := 0.25
const BUMP_HEAVE := 0.55
const BUMP_TILT := 0.35 ## rad/s per m/s, nose or side
const BUMP_HZ := 7.0
const BUMP_DAMPING := 0.38
const BUMP_MAX := 0.035
const HUM := 0.0022
const HUM_PAVED := 0.0 ## the pavement's own feel at speed is CameraRig.drive_shake

## The longest step the springs take (s); a frame takes as many as it needs.
const SPRING_STEP := 1.0 / 120.0

var _accel := Vector3.ZERO ## smoothed, car space, m/s^2
var _lean := Vector3.ZERO
var _lean_v := Vector3.ZERO
var _tilt := Quaternion.IDENTITY ## the car's tilt, smoothed
var _turn := 0.0
var _bump := Vector3.ZERO ## heave (m), pitch, roll (rad)
var _bump_v := Vector3.ZERO
var _prev := PackedFloat32Array()
var _car_id := 0
var _phys_frame := -1
var _t := 0.0


## Start over (getting into a car, or the view switched to the seat).
func reset(car: Car) -> void:
	_accel = Vector3.ZERO
	_lean = Vector3.ZERO
	_lean_v = Vector3.ZERO
	_turn = 0.0
	_bump = Vector3.ZERO
	_bump_v = Vector3.ZERO
	_car_id = car.get_instance_id() if car != null else 0
	_phys_frame = -1
	_prev.resize(0)
	if car != null:
		_tilt = _split(car.get_global_transform_interpolated().basis.get_rotation_quaternion())[1]


## The head this frame, for the car's transform `xf` (interpolated) and
## where the player is looking (`look`: turn, tilt, radians): the camera's
## transform. `eye` is where the eyes sit at rest, in the car's space.
func place(car: Car, xf: Transform3D, eye: Vector3, look: Vector2, delta: float) -> Transform3D:
	if car.get_instance_id() != _car_id:
		reset(car)
	SeatSettings.ensure_loaded()
	var k := SeatSettings.head
	_t += delta
	var q := xf.basis.get_rotation_quaternion()
	var parts := _split(q)
	var yaw_q: Quaternion = parts[0]
	var tilt: Quaternion = parts[1]
	var b := xf.basis.orthonormalized()

	# Lean: the head lags the car's acceleration, on its spring.
	var a_world := car._sway_accel if car.wheels_down > 0 else Vector3.ZERO
	var a := b.inverse() * a_world
	_accel = _accel.lerp(a, 1.0 - exp(-delta / ACCEL_TIME))
	var want := Vector3(-_accel.x / 9.81 * LEAN_SIDE, -_accel.y / 9.81 * LEAN_UP, -_accel.z / 9.81 * LEAN_ALONG) * k
	want = want.limit_length(LEAN_MAX)
	# The springs in small steps, whatever the frame rate: in one 30 fps
	# step the seat's 7 Hz spring overshoots more each frame and shook the
	# view at its limits for good (Belvedere, Medium's 30 fps cap).
	var steps := maxi(1, ceili(delta / SPRING_STEP))
	var h := delta / float(steps)
	var w := TAU * LEAN_HZ
	for _i in steps:
		_lean_v += (w * w * (want - _lean) - 2.0 * LEAN_DAMPING * w * _lean_v) * h
		_lean += _lean_v * h
	_lean = _lean.limit_length(LEAN_MAX * 1.4)

	# Horizon: the quick part of the tilt steadied.
	_tilt = _tilt.slerp(tilt, 1.0 - exp(-delta / HORIZON_TIME))
	var shown_tilt := tilt.slerp(_tilt, clampf(HORIZON * k, 0.0, 0.85))

	# Turn-in: into the corner, unless backing up or looking round.
	var turn_want := 0.0
	if car.speed > 0.0:
		turn_want = clampf(car.yaw_rate * TURN_AHEAD, -TURN_MAX, TURN_MAX) * smoothstep(1.5, 6.0, car.speed)
	turn_want *= k * (1.0 - smoothstep(0.05, 0.3, absf(look.x)))
	_turn = lerpf(_turn, turn_want, 1.0 - exp(-delta / TURN_TIME))

	# The seat: kicks from the springs, once per physics step.
	_seat(car, k)
	var bw := TAU * BUMP_HZ
	for _i in steps:
		_bump_v += (-bw * bw * _bump - 2.0 * BUMP_DAMPING * bw * _bump_v) * h
		_bump += _bump_v * h
	_bump.x = clampf(_bump.x, -BUMP_MAX, BUMP_MAX)
	_bump.y = clampf(_bump.y, -0.04, 0.04)
	_bump.z = clampf(_bump.z, -0.04, 0.04)
	var hum := _hum(car) * k

	# The head: turned on its neck, the eyes in front of and above the pivot.
	var head_rot := Basis(Vector3.UP, look.x + _turn) * Basis(Vector3.RIGHT, look.y + _bump.y)
	var back := smoothstep(0.9, 1.8, -look.x) # looking back over the right shoulder
	var off := _lean + Vector3(back * LOOK_BACK_LEAN, -back * 0.02, -back * 0.04) + Vector3(0.0, _bump.x, 0.0)
	off += Vector3(sin(_t * 71.0) * 0.4 + sin(_t * 113.0 + 0.6) * 0.6, sin(_t * 89.0 + 1.2) * 0.6 + sin(_t * 131.0) * 0.4, 0.0) * hum
	var neck := eye - NECK
	var at := neck + head_rot * NECK + off
	var rot := Basis(yaw_q * shown_tilt) * head_rot * Basis(Vector3.BACK, _bump.z)
	# Placed by the car's interpolated transform, turned by the steadied one.
	return Transform3D(rot.orthonormalized(), xf * at)


## The car's rotation as [its heading alone, the tilt on top of it].
static func _split(q: Quaternion) -> Array:
	var fwd := Basis(q) * Vector3.FORWARD
	var yaw := atan2(-fwd.x, -fwd.z)
	var yq := Quaternion(Vector3.UP, yaw)
	return [yq, (yq.inverse() * q).normalized()]


## Kicks from springs pushed in fast since the last physics step: up for
## all, the nose for the front ones (up), a side for one side.
func _seat(car: Car, k: float) -> void:
	var f := Engine.get_physics_frames()
	if f == _phys_frame:
		return
	var n := car._n
	var first := _prev.size() != n
	if first:
		_prev.resize(n)
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var heave := 0.0
	var pitch := 0.0
	var roll := 0.0
	var steps := maxi(1, f - _phys_frame) if _phys_frame >= 0 else 1
	_phys_frame = f
	for i in n:
		var c := car._compress[i]
		if not first and not car._is_leg[i] and car._hits[i] != null:
			var push := (c - _prev[i]) / (dt * steps)
			if push > BUMP_FROM:
				var p := push - BUMP_FROM
				heave += p
				pitch += p * (1.0 if car._is_front[i] else -1.0)
				roll += p * (1.0 if car._mounts[i].x < 0.0 else -1.0)
		_prev[i] = c
	if heave <= 0.0:
		return
	var per := 1.0 / float(maxi(n, 1)) * k
	_bump_v.x += heave * BUMP_HEAVE * per
	_bump_v.y += pitch * BUMP_TILT * per
	_bump_v.z += roll * BUMP_TILT * per


## How hard the ground hums through the seat (m), by how rough it is and
## how fast.
func _hum(car: Car) -> float:
	var rough := 0.0
	var down := 0
	for i in car._n:
		if car._hits[i] != null and not car._is_leg[i]:
			rough += float(GroundMap.KINDS[car._kind[i]]["bump"])
			down += 1
	if down == 0:
		return 0.0
	var share := clampf(rough / down / DriveRumble.GROUND_BUMP, 0.0, 1.2)
	return lerpf(HUM_PAVED, HUM, minf(share, 1.0)) * smoothstep(1.0, 16.0, absf(car.speed))
