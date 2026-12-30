class_name OnlineTrack
extends RefCounted
## One moving thing another game sends (a player, a police car chasing
## them), shown smoothly here: states are kept by the sender's clock and
## shown about a tenth of a second behind its latest, between the two either
## side along a curve that leaves and arrives at their speeds (Hermite);
## carried on along its speed for a moment when nothing new comes; and when
## news comes late and where it really is isn't where it was carried on to,
## the difference is eased out (EASE) rather than jumped.
##
## Every state is a Dictionary with at least t (the sender's clock, s), pos,
## rot (Quaternion) and vel; any other float keys are blended too.

## How far behind the latest state it's shown (s).
const DELAY := 0.12
## Further than this (m) and it's put there, not slid (a respawn, the jail).
const SNAP := 25.0
## Late news eased out over about this long (s).
const EASE := 0.2
## Differences smaller than this (m) a step are just its own movement.
const EASE_FROM := 0.15

## How far past the latest state it's carried on (s) before it's held.
var extrapolate := 1.0

var _buffer: Array = [] ## [sender time, state], oldest first
var _last_t := -1.0
var _offset := INF ## sender's clock to this one's (s), eased (never jumped)
var _target := INF
var _window_min := INF
var _window_t := 0.0
var _err := Vector3.ZERO
var _drawn := Vector3.INF
var _drawn_vel := Vector3.ZERO
var _drawn_at := -1.0


func _init(carry_on := 1.0) -> void:
	extrapolate = carry_on


## A state come in (older ones than the last are dropped).
func push(s: Dictionary) -> void:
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


## True once a state has come.
func has_any() -> bool:
	return _offset != INF


## Seconds since the latest state came, by this machine's clock.
func age() -> float:
	if _buffer.is_empty():
		return INF
	return Time.get_ticks_usec() / 1000000.0 - _offset - float(_buffer[-1][0])


## What to show now (`extra` per-mode carry-on: a Callable(state) -> s, or
## none), or {} before the first state.
func sample(delta: float, extra := Callable()) -> Dictionary:
	if _offset == INF:
		return {}
	# The offset eases toward the target at up to 5% of the time going by:
	# the picture runs a touch fast or slow for a moment, never jumps.
	_offset = move_toward(_offset, _target, delta * 0.05)
	var now := Time.get_ticks_usec() / 1000000.0
	var s := _at(now - _offset - DELAY, extra)
	if s.is_empty():
		return s
	# Late news: keep showing where it'd got to and ease across. (On the
	# wall clock, as the states are: a step's `delta` is game time.)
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
	return s


func _carry(s: Dictionary, ahead: float, extra: Callable) -> Dictionary:
	var out := s.duplicate()
	var most := float(extra.call(s)) if extra.is_valid() else extrapolate
	out.pos = (s.pos as Vector3) + (s.vel as Vector3) * clampf(ahead, 0.0, most)
	return out


## Where it was at the sender's time `t`.
func _at(t: float, extra: Callable) -> Dictionary:
	if _buffer.is_empty():
		return {}
	while _buffer.size() > 2 and float(_buffer[1][0]) <= t:
		_buffer.pop_front()
	var a: Array = _buffer[0]
	if _buffer.size() == 1 or t <= float(a[0]):
		return _carry(a[1], t - float(a[0]), extra)
	var b: Array = _buffer[1]
	var sa: Dictionary = a[1]
	var sb: Dictionary = b[1]
	if sa.get("mode", 0) != sb.get("mode", 0):
		return sb if t >= float(b[0]) else sa
	if t >= float(b[0]):
		return _carry(sb, t - float(b[0]), extra)
	var span := maxf(0.001, float(b[0]) - float(a[0]))
	var u := clampf((t - float(a[0])) / span, 0.0, 1.0)
	var out: Dictionary = sb.duplicate()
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
	for k: Variant in sa:
		if sa[k] is float and sb.get(k) is float and k != "t":
			out[k] = lerpf(float(sa[k]), float(sb[k]), u)
	return out
