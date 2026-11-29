class_name Rumble
extends RefCounted
## The controller's rumble: a tap for each paintball shot (heavier for the
## bigger markers), a knock for a hit that lands, a thump for being hit,
## and, held under those, the feel of the car (DriveRumble). Only while a
## controller is what's being used (InputDevice) and Vibration is on in the
## Controls menu (AimSettings).
##
## `weak` is the small fast motor (a buzz), `strong` the big one (a thud),
## both 0..1; `secs` how long. A pulse doesn't cut a stronger one short.
##
## `hold()` is a level that's kept up while it's asked for every step, and
## runs out on its own HOLD_SECS after the asking stops (out of the car, the
## game paused, a crash): nothing has to remember to switch it off. It's
## only sent to the controller when it changes enough to feel, at most
## MIN_GAP apart, or to keep it going: a few times a second driving
## steadily, not every step.

const HOLD_SECS := 0.3
const MIN_GAP := 0.05
const STEP := 0.04 ## a change smaller than this isn't worth a send
const FLOOR := 0.04 ## below this neither motor turns over: off

static var _until := 0.0
static var _level := 0.0
static var _held_w := 0.0
static var _held_s := 0.0
static var _held_until := 0.0
static var _sent_at := -1.0
## How many times hold() has gone out to the controller (tools/rumble_drive.gd).
static var sends := 0
## Seconds to use as the time instead of the clock, or -1 (tools: a headless
## run at --fixed-fps goes faster than the clock).
static var fake_now := -1.0


static func pulse(weak: float, strong: float, secs: float) -> void:
	if not _allowed():
		return
	var now := _now()
	var level := maxf(weak, strong)
	if now < _until and level < _level:
		return
	_until = now + secs
	_level = level
	_held_until = 0.0 # the pulse replaced the held level: send it again after
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), secs)


## Keep the motors at this level while it's asked for (see above).
static func hold(weak: float, strong: float) -> void:
	weak = clampf(weak, 0.0, 1.0)
	strong = clampf(strong, 0.0, 1.0)
	var now := _now()
	if now < _until:
		return # a shot's pulse plays out; the held level comes back after
	var off := weak < FLOOR and strong < FLOOR
	var change := maxf(absf(weak - _held_w), absf(strong - _held_s))
	if off:
		if now < _held_until:
			_held_until = 0.0
			_held_w = 0.0
			_held_s = 0.0
			for d in Input.get_connected_joypads():
				Input.stop_joy_vibration(d)
		return
	var running := now < _held_until - HOLD_SECS * 0.4
	if running and (change < STEP or now - _sent_at < MIN_GAP):
		return
	if not _allowed():
		return
	_held_w = weak
	_held_s = strong
	_held_until = now + HOLD_SECS
	_sent_at = now
	sends += 1
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, weak, strong, HOLD_SECS)


static func _allowed() -> bool:
	if not InputDevice.controller:
		return false
	AimSettings.ensure_loaded()
	return AimSettings.vibration


static func _now() -> float:
	return fake_now if fake_now >= 0.0 else Time.get_ticks_usec() * 0.000001
