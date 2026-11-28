class_name DriveRumble
extends RefCounted
## The feel of the car through a controller's motors, from what the car
## already works out every step (no rays, no lookups of its own):
##
##   grip     a buzz (the small motor) that comes in as the tyres start to
##            slide, before they've gone: the limit, felt in the hands, the
##            way a driver feels a tyre go light. Strongest with the
##            weight on it; a wheel the body's rolled the weight off hardly
##            counts (as with the smoke, Car._tyre_fx). Wheelspin going
##            straight is by how hard they spin: a light buzz pulling away
##            flat out, all of it for a burnout.
##   ground   a low rumble (the big motor) off the pavement: gravel, grass,
##            a field, by how bumpy the ground is (GroundMap "bump") and
##            how fast you're going over it.
##   bumps    a knock for each kerb, pothole and landing: how fast a spring
##            is pushed in. Small ones are left to the springs.
##   engine   a faint buzz with the foot down, a little more up the revs,
##            and a stutter off the limiter. Heavier vehicles put it in the
##            big motor (a diesel's shake, not a four-cylinder's whine).
##   shifts   a nudge as the gearbox changes up or down.
##   crashes  a thud by how hard the knock was (the same one that shakes
##            the camera, Car.crashed).
##
## Only for the player's own car (Car calls it while a person drives),
## only with a controller in use and Vibration on, never on a server:
## nothing is worked out otherwise. Rumble.hold sends it on, only when it
## changes enough to feel.

const GRIP := 0.5
## Car._slide is 0 up to the knee of the tyre's grip (about three quarters
## of it), 0.1 at about nine tenths (where the steering help holds full
## lock at speed), and more as it lets go: the buzz starts at the knee,
## is clearly there at the help's limit (GRIP_CURVE lifts the low end) and
## is all of it by GRIP_FULL.
const GRIP_FROM := 0.01
const GRIP_FULL := 0.4
const GRIP_CURVE := 0.6
const SPIN_FROM := 0.5 ## m/s a driven tyre turns faster than the road, going straight
const SPIN_FULL := 6.0
const GROUND := 0.32
const GROUND_BUMP := 0.03 ## GroundMap "bump" that counts as fully rough (rough grass)
const BUMP_FROM := 0.45 ## m/s a spring's pushed in before it knocks
const BUMP_SPAN := 2.2 ## m/s more for the hardest knock
const BUMP_MAX := 0.7
const ENGINE := 0.05
const ENGINE_REV := 0.07
const LIMITER := 0.2
const LIMITER_HZ := 13.0
const SHIFT := 0.16
const CRASH_FROM := 3.0 ## jolt (m/s) where a crash starts to thud (it's reported from 4)
const CRASH_SPAN := 10.0
const KICK_DECAY := 14.0 ## per second: a knock is gone in about a tenth
const THUD_DECAY := 5.0 ## a crash rings on a little longer

## What the motors were last asked for (weak, strong), for tools/rumble_drive.gd.
static var weak := 0.0
static var strong := 0.0
## What each part asked for last step, for tools/rumble_drive.gd.
static var parts := {}
## Keep `parts` up to date (tools only: off, nothing extra is written).
static var record := false

static var _car_id := 0
static var _prev := PackedFloat32Array()
static var _gear := 1
static var _kick_w := 0.0
static var _kick_s := 0.0
static var _thud := 0.0


## Every physics step while a person drives `car`. `jolt` is how much its
## velocity changed this step beyond what the tyres could do (m/s).
static func step(car: Car, delta: float, jolt: float) -> void:
	if not InputDevice.controller:
		return
	AimSettings.ensure_loaded()
	if not AimSettings.vibration:
		return
	var n := car._n
	var id := car.get_instance_id()
	if id != _car_id or _prev.size() != n:
		_car_id = id
		_prev.resize(n)
		for i in n:
			_prev[i] = car._compress[i]
		_gear = car.gear
		_kick_w = 0.0
		_kick_s = 0.0
		_thud = 0.0
	var v := absf(car.speed)
	var heavy := smoothstep(2500.0, 12000.0, car.mass)

	# Tyres: the hardest slide, the ground, the hardest knock.
	var slide := 0.0
	var spin := 0.0
	var rough := 0.0
	var down := 0
	var push := 0.0
	for i in n:
		if car._is_leg[i]:
			continue
		var c := car._compress[i]
		if car._hits[i] != null:
			down += 1
			var w := clampf(car._loads[i] / maxf(car._static_load[i], 1.0), 0.0, 1.3)
			slide = maxf(slide, car._slide[i] * w)
			spin = maxf(spin, car._wheel_spin[i])
			rough += float(GroundMap.KINDS[car._kind[i]]["bump"])
			push = maxf(push, (c - _prev[i]) / delta)
		_prev[i] = c
	var gate := smoothstep(1.0, 6.0, maxf(v, spin))
	if spin > 0.3 and absf(car.linear_velocity.dot(car.global_basis.x)) < 1.0:
		# Spinning up straight (a launch): by how hard they're spinning, so a
		# quick car pulling away flat out is a light buzz and a burnout the
		# whole of it. Sideways, or the front washing wide, it's all of it.
		gate = minf(gate, smoothstep(SPIN_FROM, SPIN_FULL, spin))
	var grip := GRIP * pow(clampf((slide - GRIP_FROM) / (GRIP_FULL - GRIP_FROM), 0.0, 1.0), GRIP_CURVE) * gate
	var ground := 0.0
	if down > 0:
		ground = GROUND * clampf(rough / down / GROUND_BUMP, 0.0, 1.2) * smoothstep(0.5, 14.0, v)
	if push > BUMP_FROM:
		var k := clampf((push - BUMP_FROM) / BUMP_SPAN, 0.0, 1.0) * BUMP_MAX
		_kick_s = maxf(_kick_s, k)
		_kick_w = maxf(_kick_w, k * 0.4)

	# Engine: only with the foot down (a steady hum at a cruise wears thin).
	var engine := 0.0
	if car.rpm > 0.0:
		var eng: Dictionary = car.spec["engine"]
		var idle := float(eng["idle_rpm"])
		var redline := float(eng["redline_rpm"])
		var thr := absf(car._throttle)
		var rev := clampf((car.rpm - idle) / maxf(redline - idle, 1.0), 0.0, 1.0)
		engine = thr * (ENGINE + ENGINE_REV * rev)
		# (A governed engine, a forklift's or a bus's, eases off before it.)
		if car.rpm > redline and thr > 0.5 and not eng.has("governor_kmh") and fmod(car._age * LIMITER_HZ, 1.0) < 0.5:
			engine += LIMITER
		if car.gear != _gear:
			if car.gear > 0 and _gear > 0:
				_kick_w = maxf(_kick_w, SHIFT * (0.5 + 0.5 * thr))
				_kick_s = maxf(_kick_s, SHIFT * 0.6 * heavy)
			_gear = car.gear

	if jolt > CRASH_FROM + 1.0:
		_thud = maxf(_thud, clampf((jolt - CRASH_FROM) / CRASH_SPAN, 0.3, 1.0))

	weak = grip + engine * (1.0 - heavy * 0.7) + _kick_w + _thud * 0.5
	strong = ground + grip * 0.25 * smoothstep(0.6, 1.0, slide) + engine * heavy + _kick_s + _thud
	if record:
		parts = {"grip": grip, "ground": ground, "engine": engine, "kick": maxf(_kick_w, _kick_s), "thud": _thud, "slide": slide}
	var decay := exp(-delta * KICK_DECAY)
	_kick_w *= decay
	_kick_s *= decay
	_thud *= exp(-delta * THUD_DECAY)
	Rumble.hold(weak, strong)
