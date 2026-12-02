class_name DriveRumble
extends RefCounted
## The feel of the car through a controller's motors, from what the car
## already works out every step (no rays, no lookups of its own). Tuned
## the way the driving games people know do it (Forza, GTA): still while
## you drive normally, nothing for the engine or the gears, a buzz only
## when the tyres are really at their limit, a light texture off the road,
## and the strong stuff kept for kerbs and crashes, short.
##
##   grip     a buzz (the small motor) as the tyres come up to their limit,
##            a hint that grows to the tyre's peak (Car.SLIDE_AT_PEAK), and
##            the big motor joining in as it goes past and the grip falls
##            away: a slide, a handbrake turn, the front washing wide, a
##            locked wheel. So the pad says "nearly" and then "gone"
##            (docs/feel.md). Not ordinary cornering, or full lock with the
##            full steering help on (just a hint there). Strongest with the
##            weight on it; a wheel the body's rolled the weight off hardly
##            counts (as with the smoke, Car._tyre_fx). Wheelspin going
##            straight only for a real burnout, not pulling away hard.
##   ground   a light rumble (the big motor) off the pavement: gravel, grass,
##            a field, by how bumpy the ground is (GroundMap "bump") and
##            how fast you're going over it.
##   bumps    a knock for each kerb, pothole and landing: how fast a spring
##            is pushed in. Off the road the ground's own bumps are the
##            rumble above, so it takes a bigger one to knock there.
##   tipping  a loaded truck's inside wheels going light (Car.tipping): a
##            slow heavy shudder on the big motor from TIP_FROM, all of it
##            as they come off the road, so the pad says "nearly over"
##            before the lean you can see does.
##   crashes  a thud by how hard the knock was (the same one that shakes
##            the camera, Car.crashed), dying away in about a third of a
##            second.
##
## Only for the player's own car (Car calls it while a person drives),
## only with a controller in use and Vibration on, never on a server:
## nothing is worked out otherwise. Rumble.hold sends it on, only when it
## changes enough to feel.

const GRIP := 0.4
## Car._slide is 0 up to the knee of the tyre's grip (about three quarters
## of it), 0.1 at about nine tenths (where the full steering help holds
## full lock at speed), Car.SLIDE_AT_PEAK at the peak, and more as it lets
## go: the buzz starts at GRIP_FROM, a hint, is GRIP_AT_PEAK of it by the
## peak and all of it by GRIP_FULL (a proper slide). The big motor joins
## from the peak, all of STRONG_SHARE of the buzz by STRONG_FULL.
const GRIP_FROM := 0.08
const GRIP_AT_PEAK := 0.35
const GRIP_FULL := 0.5
const STRONG_SHARE := 0.4
const STRONG_FULL := 0.55
const SPIN_FROM := 2.5 ## m/s a driven tyre turns faster than the road, going straight
const SPIN_FULL := 8.0
const GROUND := 0.16
const GROUND_BUMP := 0.03 ## GroundMap "bump" that counts as fully rough (rough grass)
const BUMP_FROM := 0.6 ## m/s a spring's pushed in before it knocks (on the pavement)
const BUMP_ROUGH := 1.2 ## m/s more before it knocks on fully rough ground
const BUMP_SPAN := 2.5 ## m/s more for the hardest knock
const BUMP_MAX := 0.5
const CRASH_FROM := 3.0 ## jolt (m/s) where a crash starts to thud (it's reported from 4)
const CRASH_SPAN := 12.0
const CRASH_MAX := 0.8
const TIP_FROM := 0.85 ## Car.tipping where it starts: past what a truck reaches cornering on its tyres (an empty tractor at its grip, 0.8; a loaded one with the full steering help, 0.83)
const TIP_MAX := 0.45
const KICK_DECAY := 16.0 ## per second: a knock is gone in under a tenth
const THUD_DECAY := 8.0 ## a crash rings on a little longer

## What the motors were last asked for (weak, strong), for tools/rumble_drive.gd.
static var weak := 0.0
static var strong := 0.0
## What each part asked for last step, for tools/rumble_drive.gd.
static var parts := {}
## Keep `parts` up to date (tools only: off, nothing extra is written).
static var record := false

static var _car_id := 0
static var _prev := PackedFloat32Array()
static var _kick_w := 0.0
static var _kick_s := 0.0
static var _thud := 0.0
static var _line_t := 0.0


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
		_kick_w = 0.0
		_kick_s = 0.0
		_thud = 0.0
	var v := absf(car.speed)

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
		# Spinning up straight (a launch): only a real burnout. A quick car
		# pulling away flat out spins its tyres a little (about 2.5 m/s) and
		# that's left alone. Sideways, or the front washing wide, it counts.
		gate = minf(gate, smoothstep(SPIN_FROM, SPIN_FULL, spin))
	var peak := Car.SLIDE_AT_PEAK
	var grip := GRIP * (GRIP_AT_PEAK * smoothstep(GRIP_FROM, peak, slide) + (1.0 - GRIP_AT_PEAK) * smoothstep(peak, GRIP_FULL, slide)) * gate
	var rough_share := 0.0
	if down > 0:
		rough_share = clampf(rough / down / GROUND_BUMP, 0.0, 1.2)
	var ground := GROUND * rough_share * smoothstep(0.5, 14.0, v)
	var bump_from := BUMP_FROM + BUMP_ROUGH * minf(rough_share, 1.0)
	if push > bump_from:
		var k := clampf((push - bump_from) / BUMP_SPAN, 0.0, 1.0) * BUMP_MAX
		_kick_s = maxf(_kick_s, k)
		_kick_w = maxf(_kick_w, k * 0.3)

	# A strap snatching tight: a knock through the frame by how hard.
	if car.tow_line != null and car.tow_line.is_strap:
		var t := car.tow_line.tension
		var rise := (t - _line_t) / delta
		_line_t = t
		if rise > Car.LINE_YANK:
			_kick_s = maxf(_kick_s, clampf(rise / (Car.LINE_YANK * 6.0), 0.15, 0.7))
	else:
		_line_t = 0.0

	if jolt > CRASH_FROM + 1.0:
		_thud = maxf(_thud, clampf((jolt - CRASH_FROM) / CRASH_SPAN, 0.25, 1.0) * CRASH_MAX)

	var tip := TIP_MAX * smoothstep(TIP_FROM, 1.0, car.tipping) * smoothstep(2.0, 6.0, v)
	weak = grip + _kick_w + _thud * 0.4 + tip * 0.3
	strong = ground + grip * STRONG_SHARE * smoothstep(peak, STRONG_FULL, slide) + _kick_s + _thud + tip
	if record:
		parts = {"grip": grip, "ground": ground, "kick": maxf(_kick_w, _kick_s), "thud": _thud, "slide": slide, "tip": tip}
	var decay := exp(-delta * KICK_DECAY)
	_kick_w *= decay
	_kick_s *= decay
	_thud *= exp(-delta * THUD_DECAY)
	Rumble.hold(weak, strong)
