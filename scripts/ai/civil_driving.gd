class_name CivilDriving
extends RefCounted
## Ordinary road manners for a computer driver: what a CarAutopilot (or a
## RoadFollower, far from anyone) adds on top of following its route when
## civil driving is switched on (CarAutopilot.use_civil_driving). Town
## traffic always drives this way; police on patrol can too.
##
## Each physics step `want_speed` takes the speed the route allows and
## brings it down for what's ahead; `lateral` says how far to drive left
## (+) or right (-) of the route's line. What it does:
##
##   * Looks ahead along its own route for anything in its lane (cars, the
##     followers far off, a person on foot) and keeps a gap that grows with
##     speed, braking smoothly: the Intelligent Driver Model (Treiber), gap
##     standstill_gap + speed * headway, comfortable braking comfort_brake.
##     A car off to the side moving across its lane (turning across it,
##     pulling out) counts once it would be in the lane when we got there.
##   * At each junction on the route, the rules from JunctionRules: red and
##     amber lights (TrafficSignal.lamp_at) and stop signs stop it at the
##     line (a stop sign for a full stop first; right on red after a full
##     stop when it's clear, as the Island allows); give-way signs, roundabouts,
##     slip roads and side streets onto bigger ones give way. A left turn
##     waits for a gap in the oncoming traffic, counting a car pulling off
##     the line across the way on the same green, and one that may speed
##     up; it goes on the amber if it waited through the green, and clears
##     on the red. Gaps are time gaps (gap_time, about 4.5 s; onto a
##     roundabout about 3 s), accepted a little shorter the longer it has
##     waited, but never shorter than it takes to get across (_clear_time;
##     joining traffic, 2 s). A driver going through a give-way puts a claim
##     on the junction for a few seconds that other give-way drivers respect
##     (two at a four-way stop don't go at once). Round a roundabout it's
##     straight on, with the right of way.
##   * Never enters a junction it can't get out of: if what's ahead past it
##     is stopped within a car length of the far side, it waits at the line.
##   * Changes lanes: to the left lane of a one-way street (or the right
##     lane of a wide two-way one) before turning, and out round a stopped
##     car that isn't just queueing (parked across the lane, broken down,
##     stopped to chat), when the other lane is clear. Can't get round it
##     in `patience` seconds: `want_reroute`, and the owner turns round.
##   * Keeps to the lanes painted on a street with more than one its way
##     (`lanes_on`): picks one, goes round someone slower by the next lane
##     when that gains it something and there's room (MOBIL: the following
##     model's own sums, for this lane and the next), takes the shorter
##     queue at a light, and is over in good time for a turn, for where the
##     lanes run out, and for where it's going. It signals first. Someone
##     signalling to come in gets let in, by most.
##   * Signals its turns, and off a roundabout (`turn_signal`, the lamps;
##     `turning`, what others read: a driver waiting to get on a roundabout
##     goes when the one coming is signalling off, and one at a stop sign
##     when the one coming is turning in beside it).
##   * Pulls to the right and slows, or stops, for a police car with its
##     siren on coming up behind or toward it; waiting at a red light with
##     one behind, it edges out past the line to let it through. On a
##     roundabout, queued for one, or in a junction, where there's nowhere
##     to pull over, it rolls on slowly and out of the way instead.
##   * Reacts after a human moment (`reaction`, about half a second): to a
##     car coming at it in its lane (brakes hard and swerves for the curb),
##     a person in the road (stops, honks), a crash ahead (`react_crash`:
##     stops, then carries on), being hit (`react_hit`: brakes, honks,
##     sometimes waits), and pulling away when the way clears.
##   * Honks (`honk`) by temper: held up for no reason, cut off, someone in
##     the road.
##
## `holding` is true while it's stopped on purpose (a light, a sign, a
## queue, giving way, a siren, a hold_for); `reason` says which. A stopped
## car that isn't holding counts `stuck_time`, for whoever owns it.

const SCAN_EVERY := 0.1
## How far ahead other road users are looked at (metres).
const LOOK := 80.0
## Reasons a stopped car is just waiting its turn (the cars behind queue up
## instead of going round).
## ("pass_wait": behind the car it's come to pull up past, waiting for the
## way round it to clear: see pass_first.)
const WAITING := ["red", "amber", "stop_sign", "yield", "box", "queue", "siren", "crash", "launch", "pass_wait"]
## Seconds a driver waits behind its pass_first for the way round to clear
## before it's taken as stuck (and backs out to try another way).
const PASS_WAIT_MOST := 14.0
## Metres more than its standstill gap it keeps behind its pass_first (room
## to swing a long truck out round it), and its speed going round (m/s):
## out of the lane before its nose gets there.
const PASS_ROOM := 6.0
const PASS_SPEED := 2.5

enum Turn { STRAIGHT, LEFT, RIGHT }

## The narrowest strip that's driven as a lane (m), and how far ahead of a
## turn (or where the lanes run out) a driver starts getting over for it.
const LANE_MIN := 2.8
const LANE_LOOK := 160.0

# --- the driver ---------------------------------------------------------------

## Share of the speed limit it drives at.
var speed_factor := 0.94:
	set(x):
		speed_factor = x
		_settings_dirty = true
## Time gap to the car ahead (s).
var headway := 1.4:
	set(x):
		headway = x
		_settings_dirty = true
## Bumper-to-bumper gap stopped behind a car (m).
var standstill_gap := 2.4:
	set(x):
		standstill_gap = x
		_settings_dirty = true
var max_accel := 1.6: ## m/s^2
	set(x):
		max_accel = x
		_settings_dirty = true
var comfort_brake := 2.6: ## m/s^2
	set(x):
		comfort_brake = x
		_settings_dirty = true
## Seconds before it reacts to something new.
var reaction := 0.55:
	set(x):
		reaction = x
		_settings_dirty = true
## Seconds held up before it goes round, or turns round.
var patience := 14.0:
	set(x):
		patience = x
		_settings_dirty = true
## 0 never honks .. 1 leans on it.
var temper := 0.35:
	set(x):
		temper = x
		_settings_dirty = true
## Time gap (s) it wants in the traffic it crosses or joins.
var gap_time := 4.5:
	set(x):
		gap_time = x
		_settings_dirty = true
## Brakes for every junction and sign (the tourist in July).
var tourist := false:
	set(x):
		tourist = x
		_settings_dirty = true
## Pulls over for sirens (a police car answering a call doesn't).
var pulls_over := true:
	set(x):
		pulls_over = x
		_settings_dirty = true
## Stays in the right lane (a bus).
var keeps_right := false:
	set(x):
		keeps_right = x
		_settings_dirty = true
## The car it's come to pull up just past (a tow truck's dead car,
## TrafficTows): it's no queue to wait in. Stopped behind it, the driver's
## waiting on purpose ("pass_wait", not stuck) for the way out round it to
## clear, and goes round the moment it does; anything stopped across the
## street clear of the way round doesn't hold it up.
var pass_first: Node3D = null:
	set(x):
		pass_first = x
		if _n != null:
			_n.call("set_pass_first", x)

# --- what it decided (read by the autopilot or the owner) ----------------------

var lateral := 0.0
## The middle of the lane it's in, or moving over to (as `lateral`; 0 where
## the street has one lane its way).
var lane_lat := 0.0
## The signal lamps: -1 left, 1 right, 0 off; and the turn it's about to
## make at the next junction (or off a roundabout), for other drivers.
var turn_signal := 0
var turning := 0
var holding := false
var reason := ""
var honk := false
var stuck_time := 0.0
var want_reroute := false
## The road user it's following (null if none within LOOK), and the gap.
var leader: Node3D = null
var leader_gap := INF
## What it last reacted to ("oncoming", "person", "siren", "crash", "hit").
var hazard := ""
## How many times it has: passed something, pulled over, honked (for tests).
var passes := 0
var pull_overs := 0
var honks := 0
var lane_changes := 0

var body: Node3D
var net: RoadNetwork
var rules: JunctionRules
var half_len := 2.3:
	set(x):
		half_len = x
		_settings_dirty = true
var half_wid := 0.9:
	set(x):
		half_wid = x
		_settings_dirty = true

var _route: StreetRoute = null
var _junctions: Array[Dictionary] = []
var _limit_end := PackedFloat32Array()
var _limit_kmh := PackedFloat32Array()
var _limit_room := PackedFloat32Array()
# The lanes along the route (per street on it, as _limit_*): how many its
# way, the left one's middle (as `lateral`), how wide, and the lane it has
# to be in by where (-1: any). See _prepare_lanes.
var _lane_n := PackedInt32Array()
var _lane_first := PackedFloat32Array()
var _lane_w := PackedFloat32Array()
var _lane_oneway := PackedInt32Array()
var _lane_must := PackedInt32Array()
var _lane_must_end := PackedFloat32Array()
var _lane := -1 ## the one it's in (0 the left one), -1 not worked out
var _lane_of := 0 ## of how many
var _lane_next := 0.0 ## when it next thinks about changing
var _lane_pend := 0 ## signalling to move over: -1 left, 1 right
var _lane_pend_t := 0.0
var _lane_cap := INF ## slowing to get over in time
var _siren_lat := 0.0 ## where it makes room for a siren
var _give_acc := INF ## letting someone in
var _give_t := 0.0
var _v0 := 10.0 ## the speed it'd do on its own, last step
var _near: Array = [] ## [m ahead (- behind), user, lateral] going our way
var _curb_at := -INF ## where curb_room last looked
var _curb_room := 0.0
## Keeping in to the curb (or the parked cars' strip) across any lanes,
## this far short of it (m), while driving (a bus coming up to its stop);
## negative for the lane as usual.
var to_curb := -1.0
## Room to leave at the curb for what's along it (m): the parked cars'
## strip where there are some, 0 where it's clear (TrafficBuses.stop_clear
## looks).
var curb_keep := 0.0
var _time := 0.0
var _scan_t := 0.0
## How often it looks round (s): SCAN_EVERY, or less often for a car far
## from every player (TrafficManager), where nobody sees a late reaction.
var scan_every := SCAN_EVERY
var _lead_user: RoadUsers.User = null
var _lead_along := 0.0
var _lead_since := 0.0
var _stop_at := INF
var _stop_reason := ""
var _stop_j: Dictionary = {}
var _creep := false
var _launch := 0.0
var _siren_t := -100.0
var _siren_close := false
## A car without a computer driver (the player) close behind in our lane.
var _tailed := false
## Anyone close behind in our lane (who'd hit us if we stood on the brakes).
var close_behind := false
var _startle_next := 0.0
var _hazard_t := -100.0 # when the current hazard was first seen
var _hazard_seen := ""
var _swerve_until := -100.0
var _person_at := INF # along of a person in the road
var _hold_until := -100.0
var _hold_reason := ""
var _hold_aside := false
var _hold_aside_most := INF
var _honk_until := -100.0
var _honk_next := 0.0
var _lat_target := 0.0
var _pass_node: Node3D = null
var _pass_lat := 0.0
var _behind_stopped := 0.0
var _tourist_cap := false
var _speed_mul := 1.0
var _speed_mul_until := -100.0
var _approach_cap := INF
## On a roundabout or in a junction with a siren behind: roll on clear of
## it rather than stop dead in the only lane there is.
var _siren_roll := false
## The speed _check_junctions was called with (for _clear_time).
var _check_v := 0.0
## The light's amber (for the gap a left turn looks at: the traffic coming
## is stopping, not speeding up).
var _gap_amber := false

## Honks by every civil driver so far (for tests: how often traffic honks).
static var all_honks := 0

## Junctions with a give-way driver going through: nid -> [body, until].
static var _claims := {}

## Each step runs natively (TcaCivil, native/README.md) when the library's
## loaded: `want_speed` and everything it calls, which the GDScript below
## twins exactly (CivilParity checks it). The native twin keeps what the
## driver remembers between steps; the vars above that others read (and
## the settings) are kept here and handed back and forth. `-- --no-native`
## runs the GDScript alone.
static var native_on := ClassDB.class_exists("TcaCivil") and not OS.get_cmdline_user_args().has("--no-native")
var _n: Object = null
var _settings_dirty := true


func _init(who: Node3D = null, network: RoadNetwork = null, data: StreetData = null) -> void:
	if who != null:
		attach(who, network, data)


func attach(who: Node3D, network: RoadNetwork, data: StreetData) -> void:
	body = who
	net = network
	rules = JunctionRules.of(network, data)
	if who is Car:
		half_len = float((who as Car).shape.get("length", 4.6)) * 0.5
		half_wid = float((who as Car).shape.get("width", 1.8)) * 0.5
	elif who is RoadFollower:
		half_len = (who as RoadFollower).half_length
		half_wid = (who as RoadFollower).half_width
	_scan_t = randf() * SCAN_EVERY # spread the drivers' scans over the steps
	if native_on:
		if _n == null:
			_n = ClassDB.instantiate("TcaCivil")
			RoadUsers.native()
		_n.call("bind", self, who, network, _claims,
				PackedInt64Array([JunctionRules.Rule.SIGNAL, JunctionRules.Rule.STOP, JunctionRules.Rule.YIELD]),
				Layers.SOLID, who is RoadFollower,
				PackedFloat64Array([TrafficSignal.GREEN_TIME, TrafficSignal.AMBER_TIME, TrafficSignal.ALL_RED_TIME]))
		_n.call("set_scan_t", _scan_t)
		_settings_dirty = true


## Stop where it is for a while (chatting, staring at paint): the cars
## behind go round it.
## With `aside`, it pulls over to the right as it stops (to get out), by
## up to `aside_most` metres; a negative `aside_most` pulls right in to the
## curb (or the parked cars' strip) across any lanes between, stopping
## that far short of it (a bus at a stop on a four-lane street).
func hold_for(seconds: float, why: String, aside := false, aside_most := INF) -> void:
	_hold_until = _time + seconds
	_hold_reason = why
	_hold_aside = aside
	_hold_aside_most = aside_most
	if _n != null:
		_n.call("hold_for", seconds, why, aside, aside_most)


## A hold_for still running (`holding` is only set once it's stopped).
func hold_active() -> bool:
	if _n != null and not CivilParity.on:
		return _n.call("hold_active")
	return _time < _hold_until


func release_hold() -> void:
	_hold_until = -100.0
	_hold_aside = false
	if _n != null:
		_n.call("release_hold")


## Drive faster (or slower) than usual for a while (speeding off).
func rush(factor: float, seconds: float) -> void:
	_rush_gd(factor, seconds)
	if _n != null:
		_n.call("rush", factor, seconds)


func _rush_gd(factor: float, seconds: float) -> void:
	_speed_mul = factor
	_speed_mul_until = _time + seconds


## Something to look at going by: no faster than `factor` of the usual
## speed for `seconds` (a rush already on isn't cut short).
func look(factor: float, seconds: float) -> void:
	if _n == null or CivilParity.on:
		_look_gd(factor, seconds)
	if _n != null:
		_n.call("look", factor, seconds)


func _look_gd(factor: float, seconds: float) -> void:
	if _time < _speed_mul_until and _speed_mul > 1.0:
		return
	_speed_mul = minf(factor, _speed_mul) if _time < _speed_mul_until else factor
	_speed_mul_until = maxf(_speed_mul_until, _time + seconds)


## Startled (a near miss, something seen): brake for `seconds`, or, with
## someone close behind, ease off and let them see it coming, rather than
## have them run into the back of us.
func startle(seconds: float) -> void:
	if _n == null or CivilParity.on:
		_startle_gd(seconds)
	if _n != null:
		_n.call("startle", seconds)


func _startle_gd(seconds: float) -> void:
	if close_behind:
		_rush_gd(0.6, seconds + 1.0)
		hazard = "startled_eased"
	else:
		_hold_until = maxf(_hold_until, _time + reaction + seconds)
		_hold_reason = "startled"


## A crash seen ahead: stop for a moment (after the reaction time), then
## carry on.
func react_crash(seconds := 3.0) -> void:
	if _n == null or CivilParity.on:
		hazard = "crash"
		_hold_until = maxf(_hold_until, _time + reaction + seconds)
		_hold_reason = "crash"
	if _n != null:
		_n.call("react_crash", seconds)


## Hit by someone: brake, honk, and (by temper) sit there a while.
func react_hit(wait: float) -> void:
	if _n == null or CivilParity.on:
		hazard = "hit"
		_honk_gd(0.9)
		_hold_until = maxf(_hold_until, _time + wait)
		_hold_reason = "crash"
	if _n != null:
		var h0 := honks
		_n.call("react_hit", wait)
		if not CivilParity.on:
			all_honks += honks - h0


## Honk for a moment.
func _honk(seconds: float) -> void:
	if _n == null or CivilParity.on:
		_honk_gd(seconds)
	if _n != null:
		var honked: bool = _n.call("honk_for", seconds)
		if honked and not CivilParity.on:
			all_honks += 1


func _honk_gd(seconds: float) -> void:
	if _time < _honk_next:
		return
	_honk_until = _time + seconds
	_honk_next = _time + seconds + 3.0
	honks += 1
	all_honks += 1


# --- the speed ---------------------------------------------------------------------

## The speed to drive at now (m/s), at `along` on `route` going `v`, when
## the route alone would allow `top`.
func want_speed(route: StreetRoute, along: float, v: float, top: float, delta: float) -> float:
	if _n == null:
		return _want_speed_gd(route, along, v, top, delta)
	TrafficSignal.advance(delta)
	if route != _route:
		_prepare(route)
	if CivilParity.on:
		return CivilParity.step(self, route, along, v, top, delta)
	return _want_speed_native(along, v, top, delta)


## want_speed, natively (TcaCivil).
func _want_speed_native(along: float, v: float, top: float, delta: float) -> float:
	if _settings_dirty:
		_settings_dirty = false
		_n.call("set_settings", PackedFloat64Array([speed_factor, headway, standstill_gap, max_accel, comfort_brake, reaction,
				patience, temper, gap_time, 1.0 if tourist else 0.0, 1.0 if pulls_over else 0.0, half_len, half_wid,
				1.0 if keeps_right else 0.0]))
	var h0 := honks
	var want: float = _n.call("step", along, v, top, delta, TrafficSignal.clock, scan_every, to_curb, curb_keep, want_reroute, hazard)
	if honks != h0:
		all_honks += honks - h0
	return want


## want_speed in GDScript: the twin of TcaCivil.step.
func _want_speed_gd(route: StreetRoute, along: float, v: float, top: float, delta: float) -> float:
	TrafficSignal.advance(delta)
	_time += delta
	if route != _route:
		_prepare(route)
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t += scan_every
		_scan(route, along, v)
	honk = _time < _honk_until
	if _time > _speed_mul_until:
		_speed_mul = 1.0
	var v0 := minf(top, _limit_at(along) / 3.6 * speed_factor * _speed_mul)
	if _tourist_cap:
		v0 = minf(v0, 5.5)
	v0 = minf(v0, minf(_approach_cap, _lane_cap))
	if pass_first != null and _pass_node == pass_first:
		v0 = minf(v0, PASS_SPEED)
	_v0 = v0
	var acc := max_accel * (1.0 - pow(clampf(v / maxf(v0, 0.3), 0.0, 3.0), 4.0))
	if v > v0 + 0.3:
		# Over the speed for the road (a corner coming, a lower limit): slow
		# down to it firmly, not the gentle drift the free-road term gives
		# (a tenth over is under 1 m/s^2, so a car came into its corner
		# still too fast and braked in the turn).
		acc = minf(acc, maxf((v0 - v) / 0.7, -comfort_brake * 1.4))
	if v0 < 0.31:
		acc = minf(acc, -comfort_brake)
	var hold_reason := ""
	# The car ahead, where it is now.
	leader = null
	leader_gap = INF
	if _lead_user != null and is_instance_valid(_lead_user.node):
		var lp := _lead_user.node.global_position
		var la := route.project(Vector2(lp.x, lp.z), minf(_lead_along, route.length), 15.0)
		la += _past_end(route, Vector2(lp.x, lp.z), la)
		var gap := la - along - half_len - _lead_user.half_len
		var lv := _lead_user.vel.dot(route.dir_at(la))
		leader = _lead_user.node
		leader_gap = gap
		var first := pass_first != null and _lead_user.node == pass_first
		var s0 := standstill_gap + (PASS_ROOM if first else 0.0)
		var a := _follow(v, v0, gap, v - lv, s0)
		if v < 0.5 and gap < s0 + 1.5 and lv < 0.5:
			a = minf(a, -1.0) # stopped close behind: stay put, don't creep
		if a < acc:
			acc = a
			if v < 1.0 and gap < s0 + 8.0:
				hold_reason = "queue" if _lead_waiting() else ""
				if first:
					hold_reason = "pass_wait" if _behind_stopped < PASS_WAIT_MOST else ""
	# Someone it's letting in, or the car it's moving in behind.
	acc = minf(acc, _give_acc)
	# The line it has to stop at.
	if _stop_at < INF:
		var to_line := _stop_at - along - half_len
		var a := _idm(v, v0, to_line, v, 0.5)
		if v < 0.5 and to_line < 3.0:
			a = minf(a, -1.0) # at the line: stay put
		if a < acc:
			acc = a
			if v < 1.0:
				hold_reason = _stop_reason
	elif _creep:
		v0 = minf(v0, 2.0)
	# Someone in the road.
	if _person_at < INF and _time - _hazard_t > reaction:
		var a := _idm(v, v0, _person_at - along - half_len - 0.5, v, 2.5)
		acc = minf(acc, a)
		if v < 1.0:
			hold_reason = "person"
	# A siren: over to the right, slow, or stop if it's right behind.
	if pulls_over and _time - _siren_t < 1.5 and _time - _hazard_t > reaction * 0.5:
		var cap := 0.0 if _siren_close else 3.0
		if _tailed:
			# Someone right behind (the car being chased, likely): don't stop
			# dead in front of them, roll on slowly so they're not pinned
			# between us and the police.
			cap = 3.0
		if _siren_roll:
			# On a roundabout or in a junction there's nowhere to pull over:
			# on round and off it, out of the way.
			cap = 4.0
		acc = minf(acc, max_accel * (1.0 - pow(clampf(v / maxf(cap, 0.3), 0.0, 3.0), 2.0)))
		if cap == 0.0:
			acc = minf(acc, -comfort_brake * 1.2 * signf(v))
		elif _tailed and v < cap and leader_gap > standstill_gap + 3.0 and _stop_at == INF:
			acc = maxf(acc, 0.6)
		if v < 1.0:
			hold_reason = "siren"
	# A car coming at it: stand on the brakes.
	if _time < _swerve_until:
		acc = minf(acc, -7.0)
		if v < 1.0:
			hold_reason = "hazard"
	if _time < _hold_until:
		acc = minf(acc, -comfort_brake * 1.3 if v > 0.5 else -1.0)
		if v < 1.0:
			hold_reason = _hold_reason
	acc = clampf(acc, -9.0, max_accel)
	var want := clampf(v + acc * 0.8, 0.0, maxf(top, 0.0))
	# Pulling away takes a moment.
	if v < 0.4 and want > 0.6:
		_launch += delta
		if _launch < reaction:
			want = 0.0
			hold_reason = "launch"
	elif v > 1.0:
		_launch = 0.0
	holding = hold_reason != ""
	reason = hold_reason
	if v < 0.5 and not holding:
		stuck_time += delta
	else:
		stuck_time = maxf(0.0, stuck_time - delta * 3.0)
	_steer_lateral(route, along, delta, v)
	return want


## The Intelligent Driver Model's acceleration behind something `gap`
## metres ahead (bumper to bumper) closing at `dv`.
func _idm(v: float, v0: float, gap: float, dv: float, s0: float) -> float:
	var s := maxf(gap, 0.05)
	var ss := s0 + maxf(0.0, v * headway + v * dv / (2.0 * sqrt(max_accel * comfort_brake)))
	var free := 1.0 - pow(clampf(v / maxf(v0, 0.3), 0.0, 3.0), 4.0)
	return max_accel * (free - (ss / s) * (ss / s))


## Following a car: as _idm, but it settles at the gap the driver wants
## (standstill_gap + speed * headway) at any speed up to `v0`. _idm only
## gets there well below it: behind a car going nearly as fast as the
## driver would anyway (most of town), it hung back at twice that (the
## "improved" form of the same model, Treiber and Kesting).
func _follow(v: float, v0: float, gap: float, dv: float, s0: float) -> float:
	var ss := s0 + maxf(0.0, v * headway + v * dv / (2.0 * sqrt(max_accel * comfort_brake)))
	var z := ss / maxf(gap, 0.05)
	var free := max_accel * (1.0 - pow(clampf(v / maxf(v0, 0.3), 0.0, 3.0), 4.0))
	if z >= 1.0:
		return minf(free, 0.0) + max_accel * (1.0 - z * z)
	if free < 0.05:
		return free
	return free * (1.0 - pow(z, 2.0 * max_accel / free))


## The car ahead is waiting its turn (at a light, in a queue, giving way),
## not stopped for nothing: by what its driver says, or for one without a
## computer driver (the player), by its being just short of a junction.
func _lead_waiting() -> bool:
	if _lead_user == null:
		return false
	var c := _lead_user.civil
	if c != null:
		return c.holding and c.reason in WAITING
	for j: Dictionary in _junctions:
		var line := float(j["line"])
		if _lead_along > line - 18.0 and _lead_along < float(j["exit"]) + 4.0:
			return true
	return false


## How far from the route's line to aim (a shift to add to the aim point).
func aim_shift(route: StreetRoute, at: float) -> Vector2:
	if absf(lateral) < 0.02:
		return Vector2.ZERO
	var d := route.dir_at(at)
	return Vector2(d.y, -d.x) * lateral


func _steer_lateral(route: StreetRoute, along: float, delta: float, v := 10.0) -> void:
	var target := _lat_target
	var rate := 0.9
	if _lane >= 0:
		rate = clampf(0.35 + absf(v) * 0.2, 0.35, 1.3)
	if pulls_over and _time - _siren_t < 1.5 and not _siren_roll:
		# (Not on a roundabout or in a junction: it's rolling on out of the
		# way, and over to the right on the bend was up the curb.)
		target = -_room_right(along) if _lanes_here(along) < 2 else _siren_lat
		rate = 1.4
	if to_curb >= 0.0:
		target = minf(target, -maxf(0.0, _curb_room_gd(along) - to_curb))
	if _hold_aside and _time < _hold_until:
		if _hold_aside_most < 0.0:
			target = -maxf(0.0, _curb_room_gd(along) + _hold_aside_most)
		else:
			target = minf(target, -minf(_room_right(along), _hold_aside_most))
	if _time < _swerve_until:
		target = -_room_right(along) - 1.2 # onto the curb if need be
		rate = 3.0
	if absf(target) < absf(lateral) and absf(v) < 4.0:
		# Back out into the lane from standing at the curb: only as quick
		# as it's rolling (moved over while standing still, the car's off
		# its line and its driver backs up to find it).
		rate = minf(rate, 0.1 + absf(v) * 0.25)
	lateral = move_toward(lateral, target, rate * delta)
	if turning != 0:
		turn_signal = turning
	elif _lane_pend != 0:
		turn_signal = _lane_pend
	elif absf(target - lateral) > 0.5:
		turn_signal = -1 if target > lateral else 1
	else:
		turn_signal = 0


func _room_right(along: float) -> float:
	var i := _limit_index(along)
	return _limit_room[i] if i >= 0 else 1.0


# --- the route ---------------------------------------------------------------------

## Where on the route each junction and change of street is (and the
## native twin told).
func _prepare(route: StreetRoute) -> void:
	var was := _route
	_prepare_gd(route)
	if was != null and absf(lateral) > 0.3 and route != null and not route.is_empty() and body != null:
		# A new route starts from where the car is, not from its lane's line:
		# off to the side of the old one isn't off to the side of this one.
		var me := Vector2(body.global_position.x, body.global_position.z)
		var at := route.project(me, -1.0)
		var d := route.dir_at(at)
		lateral = clampf((me - route.sample(at)).dot(Vector2(d.y, -d.x)), -4.0, 4.0)
	if _n == null:
		return
	var jd := PackedFloat64Array()
	var nids := PackedStringArray()
	for j: Dictionary in _junctions:
		var e: RoadNetwork.RoadEdge = j["in_edge"]
		var nid: String = j["nid"]
		var np: Vector2 = net.nodes[nid]
		var d: Vector2 = j["in_dir"]
		jd.append_array(PackedFloat64Array([j["line"], j["exit"], j["radius"], d.x, d.y, j["phase"], j["control"], j["turn"],
				1.0 if j["opposite"] else 0.0, 1.0 if j["major"] else 0.0, TrafficSignal.offset_of(nid),
				e.oneway, e.lanes, e.half_width, np.x, np.y, 1.0 if j["ring"] else 0.0, 1.0 if e.roundabout else 0.0,
				1.0 if j["off_ring"] else 0.0]))
		nids.append(nid)
	_n.call("set_route", route.native() if route != null else null, _limit_end, _limit_kmh, _limit_room, jd, nids)
	_n.call("set_lanes", _lane_n, _lane_first, _lane_w, _lane_oneway, _lane_must, _lane_must_end, _lane, lateral)


## Starts out in a lane (one just placed on its route), `x` (0 to 1) from
## the left one to the right.
func start_in_lane(route: StreetRoute, x: float) -> void:
	_prepare(route)
	if _lane_n.is_empty() or _lane_n[0] < 2:
		return
	_lane = clampi(int(x * _lane_n[0]), 0, _lane_n[0] - 1)
	_lane_of = _lane_n[0]
	lateral = _lane_lat(0, _lane)
	_lat_target = lateral
	lane_lat = lateral
	if _n != null:
		_n.call("set_lanes", _lane_n, _lane_first, _lane_w, _lane_oneway, _lane_must, _lane_must_end, _lane, lateral)


func _prepare_gd(route: StreetRoute) -> void:
	_route = route
	_junctions.clear()
	_stop_j = {}
	_limit_end = PackedFloat32Array()
	_limit_kmh = PackedFloat32Array()
	_limit_room = PackedFloat32Array()
	_lane_n = PackedInt32Array()
	_lane_first = PackedFloat32Array()
	_lane_w = PackedFloat32Array()
	_lane_oneway = PackedInt32Array()
	_lane_must = PackedInt32Array()
	_lane_must_end = PackedFloat32Array()
	_lane = -1
	_lane_pend = 0
	_lane_cap = INF
	_give_acc = INF
	_curb_at = -INF
	_stop_at = INF
	_lead_user = null
	_lat_target = 0.0
	_pass_node = null
	want_reroute = false
	if route == null or route.is_empty():
		return
	var es := route.edges
	var hint := 0.0
	var prev_nid := ""
	for i in es.size():
		var e := es[i]
		var end := INF
		var nid := ""
		if i < es.size() - 1:
			var f := es[i + 1]
			if e.b == f.a or e.b == f.b:
				nid = e.b
			elif e.a == f.a or e.a == f.b:
				nid = e.a
			if nid != "":
				var np: Vector2 = net.nodes[nid]
				end = _project_on(route, np, hint, e.length + 80.0)
				hint = end
		_limit_end.append(end)
		_limit_kmh.append(JunctionRules.limit_kmh(e))
		# Which way along it the route goes: toward the node it leaves by,
		# or away from the one it came in by.
		var forward := nid == e.b if nid != "" else (prev_nid == "" or prev_nid == e.a)
		_limit_room.append(_room_on(e, forward))
		var ln := lanes_on(e, forward)
		_lane_n.append(int(ln[0]))
		_lane_first.append(ln[1])
		_lane_w.append(ln[2])
		_lane_oneway.append(e.oneway)
		prev_nid = nid
		if nid == "" or end == INF:
			continue
		if net.degree(nid) < 3 and not net.signal_nodes.has(nid):
			continue
		var f2 := es[i + 1]
		var k_in := net.incident_index(nid, e, nid == e.a)
		var k_out := net.incident_index(nid, f2, nid == f2.a)
		if k_in < 0 or k_out < 0:
			continue
		var inc_in: RoadNetwork.Incident = net.incidents[nid][k_in]
		var inc_out: RoadNetwork.Incident = net.incidents[nid][k_out]
		var mouth_in := maxf(net.mouth_distance(nid, k_in), e.half_width * 0.8)
		var mouth_out := maxf(net.mouth_distance(nid, k_out), f2.half_width * 0.8)
		var din := -inc_in.dir
		var dout := inc_out.dir
		var side := dout.dot(Vector2(-din.y, din.x)) # + right
		var turn := Turn.STRAIGHT
		if side > 0.35:
			turn = Turn.RIGHT
		elif side < -0.35 or dout.dot(din) < -0.6:
			turn = Turn.LEFT
		if e.roundabout and f2.roundabout:
			# Round the ring: it bends left, but it's straight on, with the
			# right of way (no waiting for oncoming, no claim on the way in).
			turn = Turn.STRAIGHT
		var opposite := false
		for o: RoadNetwork.Incident in net.incidents[nid]:
			if o != inc_in and o.dir.dot(inc_in.dir) < -0.7 and (o.edge.oneway == 0 or (o.edge.oneway == 1) != o.at_start):
				opposite = true
		var top_rank := 0
		for o: RoadNetwork.Incident in net.incidents[nid]:
			if o.edge != e:
				top_rank = maxi(top_rank, JunctionRules.rank(o.edge))
		_junctions.append({
			"nid": nid,
			"at": end,
			"line": end - mouth_in - 1.2,
			"exit": end + mouth_out + 0.5,
			"radius": maxf(mouth_in, mouth_out) + 1.0,
			"in_dir": inc_in.dir,
			"phase": TrafficSignal.phase_of(inc_in.dir),
			"control": rules.control(nid, e),
			"turn": turn,
			"opposite": opposite,
			"ring": f2.roundabout and not e.roundabout,
			"on_ring": e.roundabout,
			"off_ring": e.roundabout and not f2.roundabout,
			"i": i,
			"major": top_rank >= 4,
			"in_edge": e,
			"out_edge": f2,
			"stopped": 0.0,
			"wait": 0.0,
			"go": false,
			"amber_go": false,
			"held_left": false,
		})
	_prepare_lanes()


## The lanes one way along a street, as they're painted (RoadMesher
## ._markings), less the strip cars park in: [how many, how far left of the
## route's line the left one's middle is, how wide].
static func lanes_on(e: RoadNetwork.RoadEdge, forward: bool) -> PackedFloat32Array:
	var one := PackedFloat32Array([1.0, 0.0, 0.0])
	if e.roundabout or (e.oneway != 0 and (e.oneway == 1) != forward):
		return one
	var carriage := e.half_width * 2.0 - e.shoulder * 2.0
	var lanes := e.lanes if e.lanes > 0 else maxi(1, roundi(carriage / RoadMesher.LANE_W))
	var right := 1 if forward else -1
	var park_right := StreetRoute.PARKING_LANE if StreetRoute.curb_parking(e, right) else 0.0
	var lo := 0.0 # how far right of the middle of the street they start
	var hi := carriage * 0.5 - park_right
	if e.oneway != 0:
		lo = -carriage * 0.5 + (StreetRoute.PARKING_LANE if StreetRoute.curb_parking(e, -right) else 0.0)
	else:
		if lanes < 4 or e.half_width < 6.0:
			return one
		lanes = lanes / 2
		hi -= e.bike_lane
	var n := mini(lanes, int((hi - lo) / LANE_MIN))
	if n < 2:
		return one
	var w := (hi - lo) / n
	return PackedFloat32Array([n, StreetRoute._lane_offset(e, forward) - lo - w * 0.5, w])


## Works out where along the route it has to be in which lane: for the next
## turn, for where the lanes run out, and the right one to pull in where
## it's going. A short stretch without lanes (across a divided road) counts
## as the lanes carrying on, and a short one with them (a widening at a
## corner) as none.
func _prepare_lanes() -> void:
	var m := _lane_n.size()
	var ends := PackedFloat32Array()
	for i in m:
		ends.append(minf(_limit_end[i], _route.length))
	var i := 0
	while i < m:
		var k := i
		while k + 1 < m and (_lane_n[k + 1] >= 2) == (_lane_n[i] >= 2):
			k += 1
		var span := ends[k] - (ends[i - 1] if i > 0 else 0.0)
		if _lane_n[i] < 2 and i > 0 and k + 1 < m and span < 45.0:
			var ring := false
			for q in range(i, k + 1):
				ring = ring or _route.edges[q].roundabout
			if not ring:
				for q in range(i, k + 1):
					_lane_n[q] = _lane_n[i - 1]
					_lane_first[q] = _lane_first[i - 1]
					_lane_w[q] = _lane_w[i - 1]
		i = k + 1
	i = 0
	while i < m:
		var k := i
		while k + 1 < m and (_lane_n[k + 1] >= 2) == (_lane_n[i] >= 2):
			k += 1
		if _lane_n[i] >= 2 and ends[k] - (ends[i - 1] if i > 0 else 0.0) < 80.0:
			for q in range(i, k + 1):
				_lane_n[q] = 1
		i = k + 1
	_lane_must.resize(m)
	_lane_must_end.resize(m)
	var turn_at := {}
	for j: Dictionary in _junctions:
		if int(j["turn"]) != Turn.STRAIGHT:
			turn_at[j["i"]] = j
	for q in range(m - 1, -1, -1):
		var n := _lane_n[q]
		_lane_must[q] = -1
		_lane_must_end[q] = INF
		if n < 2:
			continue
		if turn_at.has(q):
			_lane_must[q] = 0 if int(turn_at[q]["turn"]) == Turn.LEFT else n - 1
			_lane_must_end[q] = float(turn_at[q]["line"]) - 10.0
		elif q == m - 1:
			_lane_must[q] = n - 1
			_lane_must_end[q] = ends[q] - 15.0
		elif _lane_n[q + 1] < 2:
			_lane_must[q] = _nearest_lane(q, 0.0)
			_lane_must_end[q] = ends[q] - 20.0
		elif _lane_must[q + 1] >= 0:
			var nx := _lane_must[q + 1]
			_lane_must[q] = n - 1 if nx == _lane_n[q + 1] - 1 else mini(nx, n - 1)
			_lane_must_end[q] = _lane_must_end[q + 1]


func _lane_lat(i: int, k: int) -> float:
	return _lane_first[i] - k * _lane_w[i]


## The lane whose middle is nearest `lat` (the right one of two as near).
func _nearest_lane(i: int, lat: float) -> int:
	var best := 0
	for k in _lane_n[i]:
		if absf(_lane_lat(i, k) - lat) <= absf(_lane_lat(i, best) - lat) + 0.01:
			best = k
	return best


func _lanes_here(along: float) -> int:
	var i := _limit_index(along)
	return _lane_n[i] if i >= 0 and i < _lane_n.size() else 1


## StreetRoute.project, natively when the library's loaded.
static func _project_on(route: StreetRoute, p: Vector2, hint: float, ahead: float) -> float:
	var rn := route.native()
	if rn == null:
		return route.project(p, hint, ahead)
	var at: float = rn.call("project", p, hint, ahead)
	if CivilParity.on:
		CivilParity.route_check("project", route.project(p, hint, ahead), at)
	return at


## True if a junction on the route is within `reach` metres of `along`.
func near_junction(along: float, reach: float) -> bool:
	for j: Dictionary in _junctions:
		if float(j["line"]) - reach < along and float(j["exit"]) + reach > along:
			return true
	return false


## The street it's on at `along` (null if it doesn't know).
func edge_at(along: float) -> RoadNetwork.RoadEdge:
	if _route == null or _route.edges.is_empty():
		return null
	var i := _limit_index(along)
	return _route.edges[clampi(i, 0, _route.edges.size() - 1)]


## How far right of the lane it can pull over (m): to the curb, or to the
## strip parked cars stand in where the street has them (not into them).
func _room_on(e: RoadNetwork.RoadEdge, forward: bool) -> float:
	var lane := StreetRoute._lane_offset(e, forward)
	var edge := e.half_width - 0.35
	if StreetRoute.curb_parking(e, 1 if forward else -1):
		edge = e.half_width - StreetRoute.PARKING_LANE - 0.1
	return clampf(edge - lane - half_wid, 0.4, 2.6)


## How far right of its lane the side of it is from the curb at `along`,
## across any lanes between, less `curb_keep` (m).
func curb_room(along: float) -> float:
	if _n == null:
		return _curb_room_gd(along)
	if CivilParity.on:
		var r := _curb_room_gd(along)
		_n.call("curb_room", along, curb_keep)
		return r
	return _n.call("curb_room", along, curb_keep)


func _curb_room_gd(along: float) -> float:
	# Measured from where the route's line really runs (looked up every few
	# metres): lanes are laid out differently street to street.
	if _route == null or net == null:
		return _room_right(along)
	if absf(along - _curb_at) > 4.0:
		_curb_at = along
		var p := _route.sample(along)
		var hit := net.nearest_on_streets(p, 25.0)
		_curb_room = _room_right(along) if hit.is_empty() else (hit["edge"] as RoadNetwork.RoadEdge).half_width - float(hit["dist"]) - half_wid
	return maxf(0.0, _curb_room - curb_keep)


func _limit_index(along: float) -> int:
	for i in _limit_end.size():
		if along <= _limit_end[i]:
			return i
	return _limit_end.size() - 1


func _limit_at(along: float) -> float:
	var i := _limit_index(along)
	return _limit_kmh[i] if i >= 0 else 50.0


# --- looking round -------------------------------------------------------------------

func _scan(route: StreetRoute, along: float, v: float) -> void:
	var me := Vector2(body.global_position.x, body.global_position.z)
	# (Wide enough for the junction checks too: they look 110 m round a
	# junction up ahead.)
	var users := RoadUsers.near(body.get_tree(), me, LOOK + 120.0)
	var f3 := -body.global_basis.z
	var fwd := Vector2(f3.x, f3.z).normalized()
	var ahead: Array = [] # [along, user, lateral]
	# The next junction's line: traffic coming the other way past it is the
	# gap rules' business (a left turn's path crosses its lane), until we're
	# over the line ourselves.
	var next_line := INF
	var next_ring := false
	for j: Dictionary in _junctions:
		if along + half_len < float(j["exit"]):
			next_line = float(j["line"])
			# On a roundabout, or queued for one: nowhere to pull over.
			next_ring = bool(j["on_ring"]) or (bool(j["ring"]) and float(j["line"]) - along < 40.0)
			break
	var in_junction := along + half_len > next_line
	var multi := _lanes_here(along) >= 2
	_near.clear()
	var giving := false
	_give_acc = INF
	# Moving over to the next lane: what's ahead in it counts already.
	var moving_to := _lat_target if multi and _lane >= 0 and absf(_lat_target - lateral) > 0.3 else lateral
	var person_at := INF
	var oncoming := false
	var tailed := false
	var behind_close := false
	var siren_behind_d := INF
	var siren := false
	var siren_close := false
	for u: RoadUsers.User in users:
		if u.node == body:
			continue
		var rel := u.pos - me
		var d2 := rel.length_squared()
		if d2 > LOOK * LOOK:
			continue
		if u.siren and pulls_over:
			var d := sqrt(d2)
			var behind := rel.dot(fwd) < -1.0
			var closing := (u.vel - fwd * v).dot(-rel / maxf(d, 0.1))
			var toward := rel.dot(fwd) > 0.0 and u.fwd.dot(fwd) < -0.3 and d < 60.0
			if (behind and (closing > 0.5 or d < 30.0)) or toward:
				siren = true
				siren_close = siren_close or (behind and d < 28.0) or (toward and d < 25.0)
				if behind:
					siren_behind_d = minf(siren_behind_d, d)
		# Whipped past close by someone in a hurry (the player): a startled
		# honk, and now and then a dab of the brakes.
		if u.civil == null and not u.siren and not u.person and u.node is Car and d2 < 64.0:
			var side := absf(rel.dot(Vector2(fwd.y, -fwd.x))) - half_wid - u.half_wid
			var closing := (u.vel - fwd * v).length()
			if side < 1.2 and absf(rel.dot(fwd)) < half_len + u.half_len and closing > 11.0 and _time > _startle_next:
				_startle_next = _time + 6.0
				hazard = "near_miss"
				if randf() < 0.35 + temper:
					_honk_gd(0.5 + temper * 0.6)
				if randf() < 0.4:
					_startle_gd(0.4)
		var going_ours := multi and not u.person and u.fwd.dot(fwd) > 0.5
		if going_ours and rel.dot(fwd) < -half_len - 2.0 and rel.dot(fwd) > -60.0:
			_near.append([rel.dot(fwd), u, lateral + rel.dot(Vector2(fwd.y, -fwd.x))])
		# (Close: within two seconds at their speed, 14 m at least.)
		if rel.dot(fwd) < -half_len - 2.0 and not u.person and rel.dot(fwd) > -half_len - u.half_len - maxf(14.0, maxf(u.speed, 0.0) * 2.0) and absf(rel.dot(Vector2(fwd.y, -fwd.x))) < half_wid + u.half_wid and u.fwd.dot(fwd) > 0.5:
			behind_close = true
		if rel.dot(fwd) < -half_len - 2.0:
			# Right behind us, in our lane, and nobody's computer driver.
			if u.civil == null and not u.siren and not u.person and u.node is Car and rel.dot(fwd) > -half_len - u.half_len - 9.0 and absf(rel.dot(Vector2(fwd.y, -fwd.x))) < half_wid + u.half_wid and u.fwd.dot(fwd) > 0.5:
				tailed = true
			continue
		var au := route.project(u.pos, along, LOOK + 10.0)
		if au <= along + 0.3:
			if going_ours:
				_near.append([rel.dot(fwd), u, lateral + rel.dot(Vector2(fwd.y, -fwd.x))])
			continue
		var p := route.sample(au)
		var dir := route.dir_at(au)
		var lat := (u.pos - p).dot(Vector2(dir.y, -dir.x))
		var past := _past_end(route, u.pos, au)
		if past > 1.0 and not u.person and u.fwd.dot(dir) < -0.5:
			continue # coming the other way, further on than we're going
		au += past
		if going_ours:
			_near.append([au - along, u, lat])
		# Signalling to come into our lane from beside it: let them in.
		if not u.person and u.civil != null and u.civil.turn_signal != 0 and temper < 0.85 and u.fwd.dot(dir) > 0.5 \
				and absf(lat - lateral) > 1.5 and absf(lat - lateral) < 5.5 and (u.civil.turn_signal > 0) == (lat > lateral) and not u.siren:
			var room := au - along - half_len - u.half_len
			if room > 1.0 and room < 30.0:
				giving = true
				if _give_t < 6.0:
					_give_acc = minf(_give_acc, maxf(_follow(v, _v0, room, v - u.speed, standstill_gap), -1.3))
		var against := u.fwd.dot(dir) < -0.5 and u.speed > 1.0
		if against and body is RoadFollower:
			continue # far off, without a body: they get by each other
		if against and au > next_line - 1.0 and not in_junction:
			continue
		var reach := u.half_wid + half_wid + 0.45
		if u.person:
			reach = half_wid + 0.9
		elif u.fwd.dot(dir) < -0.5:
			# Facing us (coming, or stopped: queued in the next lane over,
			# waiting to turn): really in our lane, not just beside it. (A
			# car that stopped for one waiting at the line beside its lane
			# stopped in the junction, in that one's way: neither went.)
			reach = u.half_wid + half_wid - 0.15
		if absf(lat - lateral) > reach and (u.person or against or absf(lat - moving_to) > reach - 0.3):
			# Not in our lane yet, but crossing into it (turning across it,
			# pulling out of a side street, through a red): where it'll be
			# when we get there.
			if u.person or against or body is RoadFollower or not _crossing_us(u, lat, au, along, v, dir, reach):
				continue
		if u.person:
			person_at = minf(person_at, au)
			continue
		# Really coming at us: closing fast, a few seconds off.
		if against and not in_junction and v + u.speed > 4.0 and au - along < maxf(12.0, (v + u.speed) * 3.0):
			oncoming = true
		ahead.append([au, u, lat])
	ahead.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# Passing something: it doesn't count while we're out round it.
	if _pass_node != null:
		var still := false
		for x: Array in ahead:
			if (x[1] as RoadUsers.User).node == _pass_node:
				still = true
		if not is_instance_valid(_pass_node):
			_end_pass()
		else:
			var pp := Vector2(_pass_node.global_position.x, _pass_node.global_position.z)
			if (pp - me).dot(fwd) < -(half_len * 2.0 + 4.0) or (not still and absf(lateral - _pass_lat) > 1.0 and (pp - me).dot(fwd) < -half_len * 2.0):
				_end_pass()
	var prev := _lead_user
	_lead_user = null
	for x: Array in ahead:
		var u: RoadUsers.User = x[1]
		if u.node == _pass_node:
			continue
		_lead_user = u
		_lead_along = x[0]
		break
	# Cut off: someone new right in front, much closer than we'd follow.
	if _lead_user != null and prev != null and _lead_user.node != prev.node:
		var gap := _lead_along - along - half_len - _lead_user.half_len
		if v > 4.0 and gap < (standstill_gap + v * headway) * 0.45 and randf() < temper * 1.5:
			hazard = "cut_off"
			_honk_gd(0.6)
	# Something new and dangerous: note when it was first seen.
	var now := ""
	if oncoming:
		now = "oncoming"
	elif person_at < INF:
		now = "person"
	elif siren:
		now = "siren"
	if now != _hazard_seen:
		_hazard_seen = now
		_hazard_t = _time
		if now != "":
			hazard = now
	if oncoming and _time - _hazard_t > reaction:
		_swerve_until = _time + 2.0
	_person_at = person_at
	_tailed = tailed
	close_behind = behind_close
	if person_at < INF and _time - _hazard_t > 1.0 + reaction and v < 2.0 and randf() < 0.5 + temper * 0.5:
		_honk_gd(0.5)
	# The car being chased right behind us, the police still well back:
	# carry on as we were. Pulling over now would give it a clear road for
	# free; we pull over once the police are close (and then roll on rather
	# than pin it: see _tailed).
	if siren and tailed and siren_behind_d > 30.0 and siren_behind_d < INF:
		siren = false
	if siren and _time - _siren_t > 3.0:
		pull_overs += 1
	if siren:
		_siren_t = _time
		_siren_close = siren_close
		_siren_roll = in_junction or next_ring
	_check_pass(route, along, v, users, me, fwd)
	_check_junctions(route, along, v, users, siren)
	# (Nobody's let in forever: six seconds, then not for as long.)
	_give_t = minf(_give_t + scan_every, 12.0) if giving else maxf(0.0, _give_t - scan_every)
	_turn_lanes(along, v)
	_say_turn(along, v)


## The turn it's about to make, for its signal and for other drivers: the
## next junction's, or off the roundabout at the next way out.
func _say_turn(along: float, v: float) -> void:
	turning = 0
	var front := along + half_len
	for j: Dictionary in _junctions:
		if along - half_len > float(j["exit"]):
			continue
		if float(j["line"]) - front > maxf(22.0, v * 3.5):
			break
		if bool(j["off_ring"]):
			turning = 1
		elif not bool(j["ring"]) and not bool(j["on_ring"]):
			turning = -1 if int(j["turn"]) == Turn.LEFT else (1 if int(j["turn"]) == Turn.RIGHT else 0)
		break


## How far past the end of the route `p` is (m; 0 if it's beside it), when
## the nearest place on the route, `au`, is its end. Without it everything
## further down the street counted as standing right at the end: a car
## nearly there stopped dead for a queue facing it 20 m on, in the way out
## of a roundabout, and shut it.
static func _past_end(route: StreetRoute, p: Vector2, au: float) -> float:
	if au < (route.points.size() - 1) * StreetRoute.STEP - 0.5:
		return 0.0
	return maxf(0.0, (p - route.sample(au)).dot(route.dir_at(au)))


## A road user off to the side of our lane at `au` (`lat` off the route's
## line) moving across it fast enough to be in it when we get there.
func _crossing_us(u: RoadUsers.User, lat: float, au: float, along: float, v: float, dir: Vector2, reach: float) -> bool:
	var vlat := u.vel.dot(Vector2(dir.y, -dir.x))
	var off := lat - lateral
	if absf(vlat) < 2.0 or off * vlat > 0.0:
		return false
	var t_in := (absf(off) - reach) / absf(vlat)
	if t_in > 2.5:
		return false
	var t_out := (absf(off) + reach) / absf(vlat)
	var t_me := maxf(au - along - half_len - u.half_len, 0.0) / maxf(v, 1.0)
	return t_me < t_out + 0.5 and t_in < t_me + 1.0


## What it's doing, for debugging.
func debug_text() -> String:
	var s := "%s/%s" % [reason, hazard]
	var stop_j := _stop_j if _stop_at < INF else {}
	var lead: Variant = _lead_user.node if _lead_user != null else null
	if _n != null and not CivilParity.on:
		var info: Array = _n.call("debug_info")
		stop_j = _junctions[info[0]] if int(info[0]) >= 0 and int(info[0]) < _junctions.size() else {}
		lead = info[1]
	if not stop_j.is_empty():
		var j := stop_j
		s += " at %s (%s, rule %d, phase %d lamp %d, turn %d, stop line %.0f)" % [j["nid"], (j["in_edge"] as RoadNetwork.RoadEdge).name, j["control"], j["phase"], TrafficSignal.lamp_at(j["nid"], j["phase"]), j["turn"], j["line"]]
	if is_instance_valid(lead):
		s += " behind %s" % lead.name
	return s


func _end_pass() -> void:
	_pass_node = null
	_lat_target = 0.0


## Held up behind something that's stopped for no good reason: round it
## when the other lane's clear, or give up and turn round.
func _check_pass(route: StreetRoute, along: float, v: float, users: Array[RoadUsers.User], me: Vector2, fwd: Vector2) -> void:
	if _pass_node != null:
		return
	var u := _lead_user
	var squeeze := _lanes_here(along) < 2 and _squeeze_by()
	var first := u != null and pass_first != null and u.node == pass_first
	if u == null or u.speed > 0.8 or (_lead_waiting() and not squeeze and not first) or v > 3.0:
		_behind_stopped = 0.0
		return
	var gap := _lead_along - along - half_len - u.half_len
	if gap > 25.0:
		_behind_stopped = 0.0
		return
	_behind_stopped += scan_every
	if _behind_stopped > patience * 0.4 and randf() < temper * 0.15:
		_honk_gd(0.7)
	if _behind_stopped > patience:
		want_reroute = true
	# A bus at its stop is plainly going to sit there: out round it soon.
	var at_stop := u.civil != null and u.civil.holding and u.civil.reason == "bus_stop"
	if _behind_stopped < (scan_every if first else 1.0 if at_stop else 1.5 + patience * 0.1):
		return
	if body is RoadFollower:
		# Far from anyone, without a body: it just gets by.
		_pass_node = u.node
		_pass_lat = 0.0
		passes += 1
		_behind_stopped = 0.0
		return
	if _lanes_here(along) >= 2 and not first:
		return # round it by the next lane (_lanes), or wait
	# Out round it: past its far side by a margin.
	var lead_lat := 0.0
	var p := route.sample(_lead_along)
	var dir := route.dir_at(_lead_along)
	lead_lat = (u.pos - p).dot(Vector2(dir.y, -dir.x))
	# (Round its own dead car, a tow truck squeezes by closer: a street
	# with cars parked along the far curb leaves a rollback 0.4 m a side.)
	var shift := lead_lat + u.half_wid + half_wid + (0.4 if first else 0.7)
	if squeeze:
		# By on the right of a left turn waiting at the yellow line: only
		# if it's moved over and there's room this side of the curb (on a
		# narrow street there isn't, and it waits like everyone else).
		shift = lead_lat - u.half_wid - half_wid - 0.3
		if lead_lat < 0.2 or -shift > _curb_room_gd(_lead_along):
			return
	if shift > 4.5:
		return
	# The way out there has to be clear: nobody coming, nobody alongside.
	var from := along - 6.0
	var to := _lead_along + u.half_len + 25.0
	for o: RoadUsers.User in users:
		if o.node == body or o.node == u.node:
			continue
		if (o.pos - me).length_squared() > 140.0 * 140.0:
			continue
		var ao := route.project(o.pos, maxf(0.0, along - 10.0), 150.0)
		var po := route.sample(ao)
		var d2 := route.dir_at(ao)
		var lo := (o.pos - po).dot(Vector2(d2.y, -d2.x))
		if (shift > 0.0 and (lo < 0.8 or lo > shift + 3.5)) or (shift <= 0.0 and (lo > -0.8 or lo < shift - 3.5)):
			continue
		var coming := o.vel.dot(d2) < -0.5
		if first and not coming and absf(o.speed) < 0.5 and absf(lo - shift) > half_wid + o.half_wid + 0.2:
			continue # stopped across the street, clear of the way round
		if ao > from and ao < to:
			return
		if coming and ao > along and ao < to + o.speed * 5.0:
			return
	# And no wall or pole there (parked cars, buildings).
	var space := body.get_world_3d().direct_space_state
	var left := Vector2(fwd.y, -fwd.x)
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.SOLID
	var y := body.global_position.y + 0.7
	var a2 := me + left * shift
	var b2 := route.sample(_lead_along + u.half_len + 6.0) + left * shift
	q.from = Vector3(a2.x, y, a2.y)
	q.to = Vector3(b2.x, y, b2.y)
	if not space.intersect_ray(q).is_empty():
		return
	_pass_node = u.node
	_pass_lat = shift
	_lat_target = shift
	passes += 1
	_behind_stopped = 0.0


## A left turn waiting at the line on a green (or with no lights), and
## this driver going on or right there: by on its right, as people do on
## the Island (the police say not to; the patient don't).
func _squeeze_by() -> bool:
	if _lead_user == null or temper < 0.3:
		return false
	var c := _lead_user.civil
	if c == null or not c.holding or c.reason != "yield":
		return false
	for j: Dictionary in _junctions:
		var line := float(j["line"])
		if _lead_along < line - 8.0 or _lead_along > line + 1.0:
			continue
		var control: int = j["control"]
		var e: RoadNetwork.RoadEdge = j["in_edge"]
		if int(j["turn"]) == Turn.LEFT or not bool(j["opposite"]) or e.oneway != 0:
			return false
		if control == JunctionRules.Rule.SIGNAL:
			return TrafficSignal.lamp_at(j["nid"], j["phase"]) == 2
		return control != JunctionRules.Rule.STOP and control != JunctionRules.Rule.YIELD
	return false


## The left lane of a one-way street before a left turn, the right lane of
## a wide street before a right one.
func _turn_lanes(along: float, v: float) -> void:
	_lane_cap = INF
	if _pass_node != null:
		_lane_pend = 0
		return
	_lat_target = 0.0
	var li := _limit_index(along + maxf(v, 0.0) * 0.8)
	for j: Dictionary in _junctions:
		if along > float(j["exit"]):
			continue
		if along > float(j["line"]) and int(j["turn"]) != Turn.STRAIGHT:
			# Turning: over to its place on the next street as it goes round
			# (still over to the inside, the corner's tighter than it can turn).
			li = _limit_index(float(j["exit"]))
		break
	if li >= 0 and li < _lane_n.size() and _lane_n[li] >= 2:
		_lanes(li, along, v)
		return
	_lane = -1
	_lane_pend = 0
	lane_lat = 0.0
	for j: Dictionary in _junctions:
		var to_line := float(j["line"]) - along
		if to_line < -2.0:
			continue
		if to_line > 70.0:
			break
		var e: RoadNetwork.RoadEdge = j["in_edge"]
		var turn: int = j["turn"]
		if e.oneway != 0 and e.lanes >= 2:
			if turn == Turn.LEFT:
				_lat_target = minf(e.half_width * 0.5, e.half_width - half_wid - 0.4)
			elif turn == Turn.RIGHT:
				_lat_target = -minf(e.half_width * 0.5, e.half_width - half_wid - 0.4)
		elif e.oneway == 0 and e.lanes >= 4 and turn == Turn.RIGHT:
			_lat_target = -(e.half_width / maxf(1.0, e.lanes / 2.0)) * 0.9
		elif e.oneway == 0 and turn == Turn.LEFT and bool(j["opposite"]) and to_line < 25.0:
			# Over toward the yellow line to wait for the oncoming, as
			# Islanders do, so whoever's behind going on can get by on the
			# right (_squeeze_by). Not onto it: at 0.8 m over, the oncoming
			# went by close enough that the autopilot backed away from them.
			_lat_target = clampf(e.half_width / maxf(2.0, float(e.lanes)) - half_wid - 0.5, 0.0, 0.45)
		break


# --- lanes -----------------------------------------------------------------------------

## Which lane to be in on a street with more than one our way.
func _lanes(i: int, along: float, v: float) -> void:
	var n := _lane_n[i]
	if _lane < 0 or _lane_of != n:
		_lane = _nearest_lane(i, lateral)
		_lane_of = n
		_lane_pend = 0
	# Where it has to be, and how soon.
	var want := n - 1 if keeps_right else -1
	var urgent := 0.0
	var left := INF
	if _lane_must[i] >= 0 and _lane_must_end[i] - along < LANE_LOOK:
		want = _lane_must[i]
		left = _lane_must_end[i] - along
		urgent = clampf(1.0 - left / LANE_LOOK, 0.0, 1.0)
	var crossing := absf(lateral - _lane_lat(i, _lane)) > 0.6
	var siren := pulls_over and _time - _siren_t < 1.5
	if siren:
		_lane_pend = 0
		_make_way(i, v)
	elif not crossing and not _at_junction(along):
		if want >= 0:
			if want == _lane:
				_lane_pend = 0
			else:
				var side := signi(want - _lane)
				if _lane_pend != side:
					_lane_pend = side
					_lane_pend_t = _time
				var g := _lane_gaps(i, _lane + side)
				if _time - _lane_pend_t > 0.8 and _lane_room(g, v, urgent):
					_change_lane(side)
				elif urgent > 0.3:
					# In behind the one alongside or ahead there, and slow enough
					# to have it done in time.
					_give_acc = minf(_give_acc, maxf(_follow(v, _v0, maxf(g[0], 0.5), v - g[1], standstill_gap), -1.5))
					_lane_cap = maxf(1.0, sqrt(4.0 * maxf(left, 0.0)))
		elif _lane_pend != 0:
			if _lane + _lane_pend < 0 or _lane + _lane_pend >= n or _time - _lane_pend_t > 4.0:
				_lane_pend = 0
			elif _time - _lane_pend_t > 0.8 and _lane_room(_lane_gaps(i, _lane + _lane_pend), v, 0.0):
				_change_lane(_lane_pend)
		elif _time >= _lane_next:
			_lane_next = _time + 0.7
			_think_lane(i, v)
	lane_lat = _lane_lat(i, _lane)
	_lat_target = lane_lat


## In a junction, or just short of one: no changing lanes.
func _at_junction(along: float) -> bool:
	var front := along + half_len
	for j: Dictionary in _junctions:
		if along - half_len > float(j["exit"]):
			continue
		return front > float(j["line"]) - 8.0
	return false


func _change_lane(side: int) -> void:
	_lane += side
	_lane_pend = 0
	_lane_next = _time + 4.0 + (1.0 - temper) * 4.0
	lane_changes += 1


## Whether the next lane would be better: what the following model makes of
## the car ahead there against the one ahead here.
func _think_lane(i: int, v: float) -> void:
	if v < 1.5 and _lead_waiting():
		return
	var here := _lane_gaps(i, _lane)
	var a0 := _lane_acc(here, v)
	var gain := 0.45 - 0.25 * temper
	var best := 0
	for side: int in [1, -1]:
		var k := _lane + side
		if k < 0 or k >= _lane_n[i]:
			continue
		var g := _lane_gaps(i, k)
		var up := _lane_acc(g, v) - a0
		if up > gain and _lane_room(g, v, 0.0):
			gain = up
			best = side
		elif side == 1 and best == 0 and up > -0.05 and g[0] > 40.0 and randf() < 0.06 and _lane_room(g, v, 0.0):
			best = 1 # nothing in it: back over to the right, sooner or later
	if best != 0:
		_lane_pend = best
		_lane_pend_t = _time


func _lane_acc(g: PackedFloat64Array, v: float) -> float:
	return _follow(v, _v0, g[0], v - g[1], standstill_gap)


## What's in lane k: [room ahead, the speed of what's there, room behind,
## the speed of what's there] (bumper to bumper; 1000 m for nothing).
func _lane_gaps(i: int, k: int) -> PackedFloat64Array:
	var mid := _lane_lat(i, k)
	var out := PackedFloat64Array([1000.0, _v0, 1000.0, 0.0])
	for x: Array in _near:
		var u: RoadUsers.User = x[1]
		if absf(float(x[2]) - mid) > half_wid + u.half_wid + 0.2:
			continue
		var ds: float = x[0]
		var g := absf(ds) - half_len - u.half_len
		if ds > 0.0 and g < out[0]:
			out[0] = g
			out[1] = u.speed
		elif ds <= 0.0 and g < out[2]:
			out[2] = g
			out[3] = u.speed
	return out


## Room to move over into it, without making the one behind there brake
## hard. In a hurry to (`urgent`, 0 to 1), less will do.
func _lane_room(g: PackedFloat64Array, v: float, urgent: float) -> bool:
	return g[0] > 2.0 + maxf(0.0, v - g[1]) * (1.5 - 0.7 * urgent) + v * 0.25 * (1.0 - urgent) \
			and g[2] > 2.5 + maxf(0.0, g[3] - v) * (2.0 - 0.8 * urgent) + g[3] * 0.35 * (1.0 - urgent)


## A siren on a street with lanes: the right lane pulls in to the curb, the
## left lane of a one-way street to its own, so there's a way up the middle;
## the inside lane of a two-way street goes into the right one if it's
## empty beside it, or a little over if not.
func _make_way(i: int, v: float) -> void:
	var n := _lane_n[i]
	if _lane == n - 1:
		_siren_lat = _lane_lat(i, _lane) - 0.5
	elif _lane == 0 and _lane_oneway[i] != 0:
		_siren_lat = _lane_lat(i, 0) + 0.5
	elif _lane_room(_lane_gaps(i, _lane + 1), v, 0.8):
		_lane += 1
		_siren_lat = _lane_lat(i, _lane) - 0.5
	else:
		_siren_lat = _lane_lat(i, _lane) - 0.4


# --- junctions -------------------------------------------------------------------------

func _check_junctions(route: StreetRoute, along: float, v: float, users: Array[RoadUsers.User], siren: bool) -> void:
	_stop_at = INF
	_stop_reason = ""
	_creep = false
	_tourist_cap = false
	_approach_cap = INF
	_check_v = v
	_gap_amber = false
	var look := maxf(60.0, v * v / (2.0 * comfort_brake) + 30.0)
	var front := along + half_len
	var checked := 0
	for j: Dictionary in _junctions:
		var line := float(j["line"])
		if front > float(j["exit"]):
			continue
		var to_line := line - front
		if to_line > look or checked >= 2:
			break
		checked += 1
		var nid: String = j["nid"]
		if tourist and to_line < 22.0 and to_line > -1.0:
			_tourist_cap = true
		if to_line < -0.3:
			# Over the line: through it, whatever happens.
			if not bool(j["go"]):
				j["go"] = true
			continue
		var stop := ""
		var control: int = j["control"]
		match control:
			JunctionRules.Rule.SIGNAL:
				var lamp := TrafficSignal.lamp_at(nid, j["phase"])
				_gap_amber = lamp == 1
				# A left turn that's sat at the line through the green, the
				# oncoming never letting up, is still there when it goes to
				# amber: in real life it's been out in the junction all
				# along and goes as the light changes. Held: it may clear
				# on the red, once the whole junction is clear, the cross
				# traffic too (its green is only an all-red away). Without
				# it, a steady stream the other way held it a cycle after
				# cycle (tools/traffic_check.gd "town": 24 s on Queen Street).
				if lamp == 2:
					j["held_left"] = false
				elif lamp == 1 and int(j["turn"]) == Turn.LEFT and float(j["wait"]) > 0.0 and to_line < 3.5:
					j["held_left"] = true
				if lamp == 0 and int(j["turn"]) == Turn.LEFT and bool(j["held_left"]) and not bool(j["amber_go"]) and to_line < 3.5:
					if not _gap_clear(j, users, false):
						stop = "red"
				elif lamp == 0 and int(j["turn"]) == Turn.RIGHT and float(j["stopped"]) >= 0.9 and _gap_clear(j, users, false):
					pass # right on red, after a full stop, when it's clear (legal on the Island)
				elif lamp == 0 and int(j["turn"]) == Turn.LEFT and bool(j["amber_go"]) and to_line < 3.5:
					# Went at the end of the amber, from the line: clears on
					# the red (if nothing's coming through after all).
					if bool(j["opposite"]) and not _gap_clear(j, users, true):
						stop = "yield"
				elif lamp == 0:
					stop = "red"
					if int(j["turn"]) == Turn.RIGHT and v < 0.4 and to_line < 3.5:
						j["stopped"] = float(j["stopped"]) + scan_every
				elif lamp == 1 and to_line > v * v / (2.0 * 3.2) + 0.5 and not bool(j["go"]) \
						and not (int(j["turn"]) == Turn.LEFT and float(j["wait"]) > 0.0 and to_line < 3.5):
					# (A left turn that's waited at the line through the green
					# goes on the amber, once the way's clear, as people do.)
					stop = "amber"
				elif int(j["turn"]) == Turn.LEFT and bool(j["opposite"]) and not _gap_clear(j, users, true):
					stop = "yield"
				elif lamp == 1 and int(j["turn"]) == Turn.LEFT and to_line < 3.5:
					j["amber_go"] = true
			JunctionRules.Rule.STOP:
				if float(j["stopped"]) < 0.9:
					stop = "stop_sign"
					if v < 0.4 and to_line < 3.5:
						j["stopped"] = float(j["stopped"]) + scan_every
				elif not _gap_clear(j, users, false):
					stop = "yield"
			JunctionRules.Rule.YIELD:
				# Up to the line slowly enough to stop if it's not clear.
				if to_line < 30.0:
					_approach_cap = minf(_approach_cap, 4.0 + to_line * 0.35)
				if not _gap_clear(j, users, false):
					stop = "yield"
			_:
				if int(j["turn"]) == Turn.LEFT and bool(j["opposite"]) and not _gap_clear(j, users, true):
					stop = "yield"
		if stop == "" and not _room_after(j, along):
			stop = "box"
		if stop == "" and _siren_crossing(j, users):
			# A police car about to blow through: whatever the light says,
			# wait for it (and say so).
			stop = "siren"
			if hazard != "siren_crossing":
				hazard = "siren_crossing"
				if randf() < 0.3 + temper * 0.5:
					_honk_gd(0.4)
		if stop != "" and siren and v < 1.5 and stop in ["red", "amber", "stop_sign", "box"]:
			# A siren behind: edge out past the line, to the right, so it
			# can get by (not on into the junction if anything's coming).
			if stop != "box" and _gap_clear(j, users, false, 1.5):
				_creep = true
				_stop_at = line + 5.0
				_stop_reason = "siren"
				return
		if stop != "":
			# Waiting in the queue for it counts too: by the front, a driver
			# who's sat behind three others is ready to take a smaller gap.
			# With a siren behind, everyone behind is waiting on us too:
			# readier still (a chase boxed in at a stop sign for half a
			# minute is no game).
			if v < 0.5 and to_line < 40.0:
				j["wait"] = float(j["wait"]) + scan_every * (3.0 if siren else 1.0)
			j["go"] = false
			j["amber_go"] = false
			_stop_at = line
			_stop_reason = stop
			_stop_j = j
			return
		if not bool(j["go"]) and to_line < 12.0:
			j["go"] = true
			if control == JunctionRules.Rule.STOP or control == JunctionRules.Rule.YIELD or int(j["turn"]) == Turn.LEFT:
				_claims[nid] = [body, _time + 3.5 + float(j["radius"]) / maxf(v, 3.0)]


## Is the traffic clear enough to go: nobody moving in the junction, and
## everyone coming at it more than the wanted time gap off. `oncoming_only`
## for a left turn on a green or on the main road: only the traffic coming
## the other way counts.
func _gap_clear(j: Dictionary, users: Array[RoadUsers.User], oncoming_only: bool, need_scale := 1.0) -> bool:
	var nid: String = j["nid"]
	var waited := float(j["wait"])
	var claim: Variant = _claims.get(nid)
	# (Not onto a roundabout: each way in is a junction of its own, so the
	# claim was only ever the car in front's, and held up the one behind it
	# for five seconds, one car at a time.)
	if claim != null and waited < 15.0 and not bool(j["ring"]):
		var who: Variant = claim[0]
		if who != body and is_instance_valid(who) and float(claim[1]) > _time:
			return false
	var need := gap_time * need_scale
	var ring := bool(j["ring"])
	if ring:
		need *= 0.7 # onto a roundabout: about 3 s, as people take
	elif bool(j["major"]):
		need += 0.5
	if oncoming_only:
		need *= 0.85
	# The longer it's waited, the shorter a gap it takes; after a while,
	# any gap at all (nobody sits at a stop sign forever).
	need *= lerpf(1.0, 0.5, clampf(waited / patience, 0.0, 1.0))
	if waited > 12.0:
		need = minf(need, 1.6)
	if waited > 15.0:
		need = minf(need, 0.8) # nobody waits forever: in, whenever it isn't about to be hit
	# But never less than it takes to get across: from a standstill, a turn
	# across the oncoming lane is 4 or 5 s (a shorter gap was the crash);
	# joining the traffic (onto a roundabout, a right turn), 2 s.
	need = maxf(need, 2.0 if ring or int(j["turn"]) == Turn.RIGHT else _clear_time(float(j["radius"])))
	if body is RoadFollower and waited > 15.0:
		# Far off, without a body (nothing to hit, nobody to see it): after
		# a long wait it takes a gap a real car couldn't. A left from a stop
		# sign onto a busy street waited 25 s and more for one wide enough
		# to cross from a standstill (tools/traffic_check.gd "town").
		need = minf(need, 2.0)
	var np: Vector2 = net.nodes[nid]
	var r := float(j["radius"])
	var in_dir: Vector2 = j["in_dir"]
	for u: RoadUsers.User in users:
		if u.node == body:
			continue
		var rel := u.pos - np
		var d := rel.length()
		if d > 110.0 or (ring and d > 50.0):
			continue # (round a roundabout, only what's on it or nearly)
		if d > r * 0.6 and rel.dot(in_dir) > 0.75 * d:
			continue # on our way in, behind or beside us
		if u.person:
			if d < r:
				return false
			continue
		var spd := u.vel.length()
		if d < r + 1.0:
			# Moving in the junction, other than straight on ahead of us.
			if spd > 0.8 and u.vel.dot(-in_dir) < 0.7 * spd:
				return false
			continue
		if oncoming_only and rel.dot(-in_dir) < 0.6 * d:
			continue
		# It's signalling: off the roundabout before it gets to us, or into
		# our street from the left. Not in our way.
		if u.civil != null and u.civil.turning == 1 and (ring or (not oncoming_only and rel.dot(Vector2(-in_dir.y, in_dir.x)) > 0.6 * d)):
			continue
		var closing := -u.vel.dot(rel / d)
		if closing < 0.8:
			# A driver at the line across the way about to pull off on the
			# same green: it's going straight on, and goes first.
			if oncoming_only and waited < 6.0 and d < r + 14.0 and u.civil != null and u.speed < 0.8 \
					and u.fwd.dot(-rel / d) > 0.8 and (not u.civil.holding or u.civil.reason == "launch"):
				return false
			continue
		if oncoming_only:
			# To where its lane crosses ours, speeding up as it may (on a
			# green: on the amber it's stopping).
			if _gap_amber and closing * closing / 6.0 < d - r:
				continue # it can stop for the amber short of the junction: it will
			var dd := maxf(d - r * 0.5, 0.0)
			var arrive := dd / closing if _gap_amber else (sqrt(closing * closing + 3.0 * dd) - closing) / 1.5
			if arrive < need:
				return false
		elif (d - r) / closing < need:
			return false
	return true


## Seconds to get through a junction of radius `r` and clear of it, from
## the speed it's going (a turn no faster than 5 m/s), pulling away first.
func _clear_time(r: float) -> float:
	var v := minf(_check_v, 5.0)
	var dc := r + half_len * 2.0 + 1.0
	var t := (sqrt(v * v + 2.0 * max_accel * dc) - v) / max_accel
	if _check_v < 0.4:
		t += reaction
	return t


## A siren coming at this junction from another way (or in it): a police
## car going through, lights or not.
func _siren_crossing(j: Dictionary, users: Array[RoadUsers.User]) -> bool:
	var np: Vector2 = net.nodes[j["nid"]]
	var in_dir: Vector2 = j["in_dir"]
	var r := float(j["radius"])
	var me := Vector2(body.global_position.x, body.global_position.z)
	var f3 := -body.global_basis.z
	var fwd := Vector2(f3.x, f3.z).normalized()
	for u: RoadUsers.User in users:
		if not u.siren or u.node == body:
			continue
		var rel := u.pos - np
		var d := rel.length()
		if d > 80.0:
			continue
		if d > r and rel.dot(in_dir) > 0.7 * d:
			continue # behind us on our own way in: the pull-over handles that
		if (u.pos - me).dot(fwd) < 0.0 and u.fwd.dot(fwd) > 0.5:
			# Behind us going our way (round a roundabout, the way in
			# curving): stopping for it would block it. The pull-over's job.
			continue
		if d < r + 2.0:
			return true
		var closing := -u.vel.dot(rel / d)
		if closing > 3.0 and (d - r) / closing < 6.0:
			return true
	return false


## Room past the junction for the whole car: what's ahead beyond it isn't
## stopped within a car length of the far side.
func _room_after(j: Dictionary, along: float) -> bool:
	if _lead_user == null:
		return true
	var exit := float(j["exit"])
	if _lead_along < float(j["line"]):
		return true
	var back := _lead_along - _lead_user.half_len
	if back < exit + half_len * 2.0 + 1.0 and _lead_user.speed < 2.0:
		return false
	return true
