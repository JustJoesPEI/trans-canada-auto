class_name CarAudio
extends Node3D
## A car's sounds: the engine, the tyres, the road, the wind, and knocks.
##
## The engine is played from looping clips recorded (synthesized, by
## tools/make_car_sounds.py) at a ladder of steady revs, on the throttle
## and coasting. At any moment the two clips either side of the engine's
## revs play, each pitched to match the revs exactly, and are crossfaded;
## the on and off throttle sets are crossfaded by how hard the throttle is
## pressed. That's how racing games play real engine recordings, and it
## means the engine sounds right at every rev, not just one sample pitched
## up and down.
##
## The engine runs while someone's driving: it starts when a driver gets in
## (the starter, then it catches) and is switched off when they get out.
## Tyres, road and wind follow the car's own motion, so a parked car that
## gets shoved still scrapes and knocks.
##
## Sounds live in res://sounds/cars/<model id>/ (engine) and
## res://sounds/cars/shared/ (everything else). A model can borrow another's
## engine with "sound" in CarModels (the id whose folder it plays; "" for
## none, an electric car). A model with no engine folder has no engine sound.

const DIR := "res://sounds/cars/"
## The Sound autoload's script, for its constants (the autoload itself is
## looked up at /root/Sound, so this also runs in tool scripts without it).
const SoundSettings := preload("res://scripts/autoload/sound.gd")

## Overall levels, dB.
const ENGINE_DB := 0.0
const ROAD_DB := -9.0
const WIND_DB := -13.0
const SQUEAL_DB := -13.0
## The squeal's hint: from this `skid` (about nine tenths of the grip) up to
## this share of it by the tyre's peak (Car.SLIDE_AT_PEAK), then the rest by
## SQUEAL_FULL (a proper slide).
const SQUEAL_FROM := 0.1
const SQUEAL_HINT := 0.22
const SQUEAL_FULL := 0.65
## Coming up to the limit you hear the rubber scrub (its own clip, a rough
## hiss with the tread ringing in it), all of it by the tyre's peak and kept
## under the squeal; the squeal itself (tread blocks stick-slipping, one or
## two tones locking in and handing over) only comes in as the grip goes.
## They used to be one clip, four steady tones at once, played quietly for
## the hint: a whistle at every level (Joe, 2027-01-01: "make the tyre
## squeal sound better").
const SCRUB_DB := -14.0
const OFFROAD_DB := -8.0
const MUD_DB := -6.0
const KNOCK_DB := -1.0
const BUMP_DB := -5.0
const POP_DB := -2.0
const HORN_DB := -4.0
## The click into gear (tools/make_dash_sounds.py).
const CLICK_DB := -13.0

## The rev limiter: at the redline with the throttle down the fuel's cut,
## the revs drop LIMIT_DIP and catch again, LIMIT_HZ times a second, the
## engine firing only for the first LIMIT_ON of each bounce. It's the sound
## that says "change up" in every car, and the one this used to be missing:
## the engine just held one steady note.
const LIMIT_HZ := 17.0
const LIMIT_DIP := 380.0
const LIMIT_ON := 0.45
## While the fuel's cut the engine goes this much quieter (dB): with only
## the coasting sound swapped in the stutter was too polite to notice.
const LIMIT_CUT_DB := -10.0
## Up near the redline the engine works harder: the on-throttle sound comes
## up this much (dB) over the top quarter of the revs, so you hear it climb.
const TOP_END_DB := 2.5
## The engine never sits quite still: its level and pitch wander a little,
## slowly, on two waves that never line up with each other or with the
## loops. Without it a loop's own pattern comes round every few seconds and
## you hear the repeat (Joe, 2026-12-02: "every 2.4, that's the drown").
const WANDER_DB := 1.2
## Stabbing the throttle: the manifold fills and the first full firings
## bark down the pipe before the revs have caught up, so the engine jumps
## up to TIP_IN_DB louder and settles back over TIP_IN_TIME seconds. How
## hard it barks is how quickly the pedal went down (a pad squeezed in
## slowly barely does it; a key or a stab, all of it). Without it the
## throttle only crossfaded from the coasting sound to the pulling one, and
## flooring it didn't answer back.
const TIP_IN_DB := 3.5
const TIP_IN_TIME := 0.3
const WANDER_PITCH := 0.004

## The road's roar under load (cornering or braking hard): from LOAD_FROM g,
## all of it LOAD_SPAN g later, up to (1 + LOAD_SWELL) times as loud.
const LOAD_FROM := 0.25
const LOAD_SPAN := 0.55
const LOAD_SWELL := 0.9

## How keen each engine is to pop and crackle on the overrun (0 never); a
## model can set its own with "pops" in CarModels.
const POPS := {"pony_gt": 1.0, "halfton": 0.25}

var car: Car

var _rungs: Array[float] = [] # the revs of each clip on the ladder
## How the clips are pitched between rungs: 1 is "twice the revs, twice the
## pitch". Recorded engines whose recording covers a narrower range than the
## game car revs through use less, from their engine.json.
var _pitch_exponent := 1.0
## Engines built cycle by cycle (engine.json "aligned", tools/make_car_sounds.py
## render_cycles): every clip holds a whole number of the engine's cycles and
## starts on cylinder 1's firing, so a clip coming in is started at the same
## point of the engine's turn as one already playing, and the two blend as one
## engine instead of two a little out of step. Clips in step add up more than
## unrelated ones, so neighbouring rungs are blended by how alike they are
## ("blend_correlation", measured when they were made) to keep the level even.
var _aligned := false
var _blend_rho := 0.0
var _rung_of := {} # an aligned engine loop's player -> its rung's revs
var _on: Array[AudioStreamPlayer3D] = []
var _off: Array[AudioStreamPlayer3D] = []
var _start: AudioStreamPlayer3D
var _oneshots: Array[AudioStreamPlayer3D] = [] # pops, knocks and bumps share these
var _road: AudioStreamPlayer3D
var _wind: AudioStreamPlayer3D
var _squeal: AudioStreamPlayer3D
var _scrub: AudioStreamPlayer3D
var _offroad: AudioStreamPlayer3D # tyres on grass and dirt
var _mud: AudioStreamPlayer3D # churning through mud
var _soft := 0.0 # how much of the tyres' sound is off the pavement, eased
var _churn := 0.0

var _running := false
var _engine_gain := 0.0
var _engine_wait := 0.0 # seconds before the loops come in after key-on
var _rpm := 0.0
var _load := 0.0
var _prev_throttle := 0.0
var _pedal_fast := 0.0 # the throttle followed quickly and slowly: the gap is how fast it went down
var _pedal_slow := 0.0
var _tip := 0.0 # the throttle's bark, 0 to 1 (TIP_IN_DB)
var _skid := 0.0
var _tyre_load := 0.0
var _squeal_gain := 0.0
## Where this node sits on the car (the exhaust), kept while it follows the
## car's drawn (interpolated) place each frame.
var _offset := Transform3D.IDENTITY
var _knock_cool := 0.0
var _pop_cool := 0.0
var _was_shifting := false
var _limit_phase := 0.0
var _limit_cut := 0.0 # 1 while the limiter has the fuel cut, eased a few ms
var _wander_t := randf() * 100.0
var _wander_f := Vector4(randf_range(0.31, 0.47), randf_range(0.83, 1.19), randf_range(0.23, 0.37), randf_range(0.71, 1.07)) # Hz
var _rig: CameraRig
var _mine := false # the player's car: its sounds go through the PlayerCar bus
var _inside := 0.0 # how far into the driver's seat view, 0 to 1
var _horn: AudioStreamPlayer3D
var _horn_kind := "car"
var _horn_pitch := 1.0
var _horn_gain := 0.0
var _horn_time := 0.0 # how long it's been held


func _ready() -> void:
	car = get_parent() as Car
	var shape: Dictionary = car.shape
	# The exhaust is what you hear most from behind: put the engine there.
	_offset = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.4, float(shape["rear_axle"]) * 0.9))
	# The camera follows where the car is drawn, which physics interpolation
	# puts between physics steps; the sounds have to come from the same
	# place, or below 60 fps the car's sound slides back and forth against
	# the camera every frame (a fluttering, choppy engine, side to side).
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_follow_car()
	_road = _player(_load_stream(DIR + "shared/road.ogg", true))
	_wind = _player(_load_stream(DIR + "shared/wind.ogg", true))
	_squeal = _player(_load_stream(DIR + "shared/tyre_squeal.ogg", true))
	_scrub = _player(_load_stream(DIR + "shared/tyre_scrub.ogg", true))
	_offroad = _player(_load_stream(DIR + "shared/offroad.ogg", true))
	_mud = _player(_load_stream(DIR + "shared/mud.ogg", true))
	for i in 3:
		_oneshots.append(_player(null))
	# The horn: a car's two-tone, a truck's air horn or a forklift's buzzer
	# ("horn" in the shape), pitched a little lower the bigger the car.
	_horn_kind = str(shape.get("horn", "car"))
	_horn = _player(_load_stream(DIR + "shared/horn_%s.ogg" % _horn_kind, true))
	_horn.position = Vector3(0.0, 0.3, float(shape["front_axle"]) - 0.4) - _offset.origin
	_horn_pitch = float(shape.get("horn_pitch", clampf(1.12 - (car.mass - 1200.0) / 9000.0, 0.82, 1.12) if _horn_kind == "car" else 1.0))
	car.crashed.connect(_on_crashed)
	car.bumped.connect(_on_bumped)
	_rpm = float(car.spec["engine"]["idle_rpm"])


## A different horn (the custom shop's): "car", "air" or "buzz", and its
## pitch (0 for the usual for this vehicle).
func set_horn(kind: String, pitch := 0.0) -> void:
	_horn_kind = kind
	_horn.stop()
	_horn.stream = _load_stream(DIR + "shared/horn_%s.ogg" % kind, true)
	_horn_pitch = pitch if pitch > 0.0 else float(car.shape.get("horn_pitch", clampf(1.12 - (car.mass - 1200.0) / 9000.0, 0.82, 1.12) if kind == "car" else 1.0))


## Past this from the camera (m) a car nobody's driving isn't updated (it
## can't be heard past 220).
const FAR := 260.0


func _exit_tree() -> void:
	# Let go of everything playing, so nothing's left in the mixer.
	for p in get_children():
		if p is AudioStreamPlayer3D:
			p.stop()
			p.stream = null


func _process(delta: float) -> void:
	# Nothing to hear: a car held still parked with nothing playing, or one
	# nobody's driving well past where it can be heard (220 m). Every real
	# car has one of these, with nine players to move and set each frame.
	if car.driver == null and not _mine and _inside <= 0.0:
		if car.freeze and not car.rail and not _running and not _horn.playing:
			return
		if Car.camera_position(car).distance_squared_to(car.global_position) > FAR * FAR:
			return
	_follow_car()
	_update_inside(delta)
	# A stalled engine (paint in the intake) dies like a key-off, with its
	# stop clip, and catches again with the start clip once it's clean.
	var on := car.driver != null and not car.stalled
	if on and not _running:
		_key_on()
	elif not on and _running:
		_key_off()
	_update_engine(delta)
	_update_motion(delta)
	_update_horn(delta)
	_knock_cool = maxf(0.0, _knock_cool - delta)
	_pop_cool = maxf(0.0, _pop_cool - delta)


func _follow_car() -> void:
	global_transform = car.get_global_transform_interpolated() * _offset


# --- engine --------------------------------------------------------------------------

## The folder the engine's clips come from: the model's own, or the one
## its "sound" names.
func _engine_dir() -> String:
	return DIR + _engine_id() + "/"


func _engine_id() -> String:
	return str(CarModels.get_model(car.model_id).get("sound", car.model_id))


func _build_engine() -> bool:
	if _engine_id() == "":
		return false
	if not _rungs.is_empty():
		return true
	var dir := _engine_dir()
	# Run from the project (the editor, the tools), a clip that's been
	# replaced leaves its import record behind (git ignores those), and
	# the folder still lists it: an old clip, out of step with the new ones,
	# mixed in at its revs (a swish at every hand-over, 2026-12-02). Only
	# clips whose file is there count. (An exported game has only the
	# import records, all of them current.)
	var from_source := not OS.has_feature("template")
	for f in ResourceLoader.list_directory(dir):
		if f.begins_with("on_") and f.ends_with(".ogg"):
			if from_source and not FileAccess.file_exists(dir + f):
				continue
			_rungs.append(float(f.trim_prefix("on_").trim_suffix(".ogg")))
	if _rungs.is_empty():
		return false
	_rungs.sort()
	var info_path := dir + "engine.json"
	if FileAccess.file_exists(info_path):
		var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(info_path))
		if info is Dictionary:
			_pitch_exponent = float((info as Dictionary).get("pitch_exponent", 1.0))
			_aligned = bool((info as Dictionary).get("aligned", false))
			_blend_rho = float((info as Dictionary).get("blend_correlation", 0.0))
	for r in _rungs:
		_on.append(_player(_load_stream(dir + "on_%d.ogg" % int(r), true)))
		_off.append(_player(_load_stream(dir + "off_%d.ogg" % int(r), true)))
		if _aligned:
			_rung_of[_on[-1]] = r
			_rung_of[_off[-1]] = r
	_start = _player(null)
	return true


func _key_on() -> void:
	_running = true
	if not _build_engine():
		return
	_engine_gain = 0.0
	_rpm = float(car.spec["engine"]["idle_rpm"])
	var s := _load_stream(_engine_dir() + "start.ogg", false)
	_engine_wait = 0.0
	if s != null:
		_start.stream = s
		_start.volume_db = ENGINE_DB
		_start.play()
		# The clip ends idling; the loops take over for its last moments.
		_engine_wait = maxf(0.0, s.get_length() - 0.55)


func _key_off() -> void:
	_running = false
	if _rungs.is_empty():
		return
	_start.stop()
	var s := _load_stream(_engine_dir() + "stop.ogg", false)
	if s != null and _engine_gain > 0.3:
		_start.stream = s
		_start.volume_db = ENGINE_DB
		_start.play()


func _update_engine(delta: float) -> void:
	if _rungs.is_empty():
		return
	var eng: Dictionary = car.spec["engine"]
	var idle := float(eng["idle_rpm"])
	var redline := float(eng["redline_rpm"])
	var throttle := absf(car.throttle_input())
	var shifting := car.is_shifting()
	var limiting := car.at_limiter() and _running

	# Engine gain: in once the key-on clip has caught, out at key-off.
	if _running:
		_engine_wait -= delta
		if throttle > 0.1 and _engine_wait > 0.0 and _start.get_playback_position() > 1.0:
			# Foot down before it's settled: hand over now.
			_engine_wait = 0.0
		if _engine_wait <= 0.0:
			_engine_gain = move_toward(_engine_gain, 1.0, delta / 0.35)
			if _start.playing and _engine_gain > 0.5 and _start.stream.resource_path.ends_with("start.ogg"):
				_start.volume_db = ENGINE_DB + linear_to_db(maxf(1.0 - _engine_gain, 0.001) * 2.0)
	else:
		_engine_gain = move_toward(_engine_gain, 0.0, delta / 0.08)

	# Revs and load, with a touch of the engine's own inertia.
	var target := clampf(car.shown_rpm, idle * 0.9, redline * 1.05)
	var want_load := 0.15 if shifting else throttle
	if car.tool != null:
		# Driving the hydraulic pump loads the engine too.
		want_load = maxf(want_load, car.tool.motion() * 0.7)
	if limiting:
		# Bouncing off the limiter: the revs fall away while the fuel's cut
		# and snap back as it fires, quicker than the usual easing follows.
		_limit_phase = fmod(_limit_phase + delta * LIMIT_HZ, 1.0)
		var firing := _limit_phase < LIMIT_ON
		var fall := 0.0 if firing else (_limit_phase - LIMIT_ON) / (1.0 - LIMIT_ON)
		target = redline - LIMIT_DIP * sqrt(fall)
		want_load = 1.0 if firing else 0.05
		_rpm = lerpf(_rpm, target, 1.0 - exp(-delta / 0.012))
		_load = lerpf(_load, want_load, 1.0 - exp(-delta / 0.01))
		_limit_cut = lerpf(_limit_cut, 0.0 if firing else 1.0, 1.0 - exp(-delta / 0.006))
	else:
		_limit_phase = 0.0
		_limit_cut = move_toward(_limit_cut, 0.0, delta / 0.03)
		# (Through a shift Car.shown_rpm falls, or blips up, to the new gear.)
		_rpm = lerpf(_rpm, target, 1.0 - exp(-delta / (0.04 if target > _rpm else 0.07)))
		_load = lerpf(_load, want_load, 1.0 - exp(-delta / 0.06))

	# The bark on a stab of the throttle (TIP_IN_DB), only with it running
	# and in gear, not bouncing off the limiter.
	_pedal_fast = lerpf(_pedal_fast, throttle, 1.0 - exp(-delta / 0.03))
	_pedal_slow = lerpf(_pedal_slow, throttle, 1.0 - exp(-delta / 0.25))
	var stab := clampf((_pedal_fast - _pedal_slow) * 2.0, 0.0, 1.0) if _running and not shifting and not limiting else 0.0
	_tip = maxf(_tip * exp(-delta / TIP_IN_TIME), stab)

	# Overrun pops: lifting off at high revs, the odd one on an upshift, and
	# now and then while coasting down from high revs.
	var pops := float(CarModels.get_model(car.model_id).get("pops", POPS.get(_engine_id(), 0.0)))
	if pops > 0.0 and _running and _engine_gain > 0.9:
		var high := _rpm > redline * 0.5
		if high and _prev_throttle > 0.6 and throttle < 0.1 and randf() < 0.75 * pops:
			_pop_burst(randi_range(1, 3))
		elif shifting and not _was_shifting and randf() < 0.35 * pops:
			_pop_burst(1)
		elif high and throttle < 0.05 and randf() < delta * 0.7 * pops:
			_pop_burst(1)
	_prev_throttle = throttle
	if _running and _engine_gain > 0.5 and shifting != _was_shifting and not shifting:
		# The gearbox taking the new gear.
		var cs := _load_stream(DIR + "shared/gear_click_%d.ogg" % randi_range(0, 2), false)
		_oneshot(cs, CLICK_DB + 4.0 * _inside, randf_range(0.94, 1.06))
	_was_shifting = shifting

	# The slow wander (WANDER_DB, WANDER_PITCH), the same for every clip so
	# clips in step stay in step.
	_wander_t += delta
	var t := _wander_t * TAU
	var wander_db := WANDER_DB * (0.6 * sin(t * _wander_f.x) + 0.4 * sin(t * _wander_f.y))
	var wander_pitch := 1.0 + WANDER_PITCH * (0.6 * sin(t * _wander_f.z + 1.3) + 0.4 * sin(t * _wander_f.w + 0.4))

	# Where the revs sit on the ladder, and the two clips either side.
	var n := _rungs.size()
	var x := 0.0
	if _rpm <= _rungs[0]:
		x = 0.0
	elif _rpm >= _rungs[n - 1]:
		x = n - 1.0
	else:
		for i in range(1, n):
			if _rpm <= _rungs[i]:
				x = i - 1 + log(_rpm / _rungs[i - 1]) / log(_rungs[i] / _rungs[i - 1])
				break
	var lo := mini(int(x), n - 2)
	var f := x - lo
	var cut := db_to_linear(LIMIT_CUT_DB * _limit_cut)
	var g_on := sin(_load * PI * 0.5) * _engine_gain * cut * db_to_linear(TOP_END_DB * smoothstep(0.75, 1.0, _rpm / redline) + TIP_IN_DB * _tip)
	var g_off := cos(_load * PI * 0.5) * _engine_gain * cut
	for i in n:
		var w := 0.0
		if i == lo:
			w = _rung_weight(1.0 - f)
		elif i == lo + 1:
			w = _rung_weight(f)
		var pitch := clampf(pow(_rpm / _rungs[i], _pitch_exponent) * wander_pitch, 0.5, 2.0)
		_drive_loop(_on[i], w * g_on, pitch, ENGINE_DB + wander_db)
		_drive_loop(_off[i], w * g_off, pitch, ENGINE_DB + wander_db)


## A rung's share of the blend, u of the way to it: by power for clips that
## play out of step (cos and sin), by amount for clips in step, as alike as
## the engine's clips are.
func _rung_weight(u: float) -> float:
	if not _aligned:
		return sin(u * PI * 0.5)
	var v := 1.0 - u
	return u / sqrt(u * u + v * v + 2.0 * _blend_rho * u * v)


## Where a looping clip starts: anywhere, so two cars never sound in step;
## an aligned engine's clip at the same point of the engine's turn as one
## of its clips already playing (a cycle, two turns, is 120 / revs seconds of
## a clip). Godot's playback runs up to 128 samples ahead of what's heard;
## half of that is allowed for.
func _loop_start(p: AudioStreamPlayer3D) -> float:
	var length := p.stream.get_length()
	if _rung_of.has(p):
		var cyc := 120.0 / float(_rung_of[p])
		for q: AudioStreamPlayer3D in _rung_of:
			if q != p and q.playing:
				var qc := 120.0 / float(_rung_of[q])
				var turn := fposmod(q.get_playback_position() - 64.0 / 44100.0, qc) / qc
				var whole := float(randi_range(0, maxi(int(length / cyc) - 1, 0)))
				return (whole + turn) * cyc
	return randf() * length


func _pop_burst(count: int) -> void:
	if _pop_cool > 0.0:
		return
	_pop_cool = 0.35
	var s := _load_stream(_engine_dir() + "pop_%d.ogg" % randi_range(0, 3), false)
	_oneshot(s, POP_DB - 3.0 + count, randf_range(0.92, 1.08))


# --- tyres, road, wind ---------------------------------------------------------------

func _update_motion(delta: float) -> void:
	var v := car.linear_velocity.length()
	var on_road := car.wheels_down > 0
	# How hard the tyres are sliding, each by the weight on it (as the
	# rumble has it, DriveRumble): a tyre the body's rolled the weight off
	# slides early in a hard corner without doing much, and isn't the one
	# you hear.
	var slid := 0.0
	if on_road:
		for i in car._n:
			if car._hits[i] != null and not car._is_leg[i]:
				slid = maxf(slid, car._slide[i] * clampf(car._loads[i] / maxf(car._static_load[i], 1.0), 0.0, 1.3))
	_skid = lerpf(_skid, minf(slid, 1.0), 1.0 - exp(-delta / 0.07))
	var sp := clampf(v / 30.0, 0.0, 1.0) if on_road else 0.0
	# Off the pavement the road's hum gives way to grass swishing and
	# lumps knocking, and in mud to squelching, louder the more the wheels
	# churn (they're loud even crawling, if they're spinning).
	var off := 1.0 if on_road and car.ground != GroundMap.PAVED else 0.0
	_soft = lerpf(_soft, off, 1.0 - exp(-delta / 0.15))
	var spin := 0.0
	for w: float in car._wheel_spin:
		spin = maxf(spin, w)
	var churn := clampf(v / 6.0 + spin / 4.0, 0.0, 1.2) * smoothstep(0.4, 0.9, car.ground_soft) * off
	_churn = lerpf(_churn, churn, 1.0 - exp(-delta / 0.12))
	# The tyres working: cornering hard or braking hard, the road's roar
	# swells and drops a little (loaded rubber), well before any squeal. How
	# hard the car is pushed along the ground, in g, smoothed.
	var push := Vector2(car._sway_accel.x, car._sway_accel.z).length() / 9.81 if on_road else 0.0
	_tyre_load = lerpf(_tyre_load, clampf((push - LOAD_FROM) / LOAD_SPAN, 0.0, 1.0), 1.0 - exp(-delta / 0.15))
	var loaded := _tyre_load * smoothstep(3.0, 10.0, v)
	_drive_loop(_road, pow(sp, 1.2) * (1.0 - _soft) * (1.0 + LOAD_SWELL * loaded), 0.7 + 0.6 * sp - 0.08 * loaded, ROAD_DB)
	var osp := clampf(v / 20.0, 0.0, 1.0)
	_drive_loop(_offroad, pow(osp, 1.1) * _soft, 0.75 + 0.5 * osp, OFFROAD_DB)
	_drive_loop(_mud, _churn, 0.85 + 0.3 * clampf(spin / 4.0, 0.0, 1.0), MUD_DB)
	var ws := clampf(v / 45.0, 0.0, 1.4)
	# (from the seat the glass keeps most of the wind out)
	_drive_loop(_wind, ws * ws * (1.0 - 0.6 * _inside), 0.8 + 0.4 * ws, WIND_DB)
	# The squeal tells you the limit before your eyes do (docs/feel.md, "What
	# tells you"): nothing for a brisk corner in town, a soft hiss coming in
	# from about nine tenths of the grip and up to SQUEAL_HINT by the tyre's
	# peak (Car.SLIDE_AT_PEAK), so you hear it coming; then past the peak,
	# where the grip falls away, the real squeal, loud for a proper slide: a
	# locked wheel, a spin, a drift. It builds over a moment and fades
	# quicker, so a twitch of slip on a bump or a lane change doesn't chirp.
	# The hint is the scrub clip (SCRUB_DB), the squeal clip coming in as
	# the grip goes; both up a touch with speed, the squeal past the peak.
	#
	# Slow, it's a scrub, not a squeal (a car crawling round a corner on
	# full lock); a wheel spinning on the spot still screams.
	var peak := Car.SLIDE_AT_PEAK
	var sk := SQUEAL_HINT * smoothstep(SQUEAL_FROM, peak, _skid) + (1.0 - SQUEAL_HINT) * smoothstep(peak, SQUEAL_FULL, _skid)
	sk *= maxf(smoothstep(3.0, 14.0, v), clampf(spin / 10.0, 0.0, 1.0))
	_squeal_gain = move_toward(_squeal_gain, sk, delta / (0.25 if sk > _squeal_gain else 0.12))
	var past := smoothstep(peak, SQUEAL_FULL, _skid)
	var fast := clampf(v / 30.0, 0.0, 1.0)
	var scrub := minf(_squeal_gain / SQUEAL_HINT, 1.0)
	_drive_loop(_scrub, scrub * (1.0 - 0.3 * past), 0.9 + 0.2 * fast, SCRUB_DB)
	var squeal := smoothstep(SQUEAL_HINT * 0.5, 1.0, _squeal_gain)
	_drive_loop(_squeal, squeal, 0.93 + 0.05 * past + 0.03 * fast, SQUEAL_DB)


## The horn sounds while it's held: in quickly, out with a short tail (an
## air horn's longer, sagging in pitch as the air runs out).
func _update_horn(delta: float) -> void:
	var held := car.driver != null and Input.is_action_pressed("horn") and not car.net_puppet and not GamePause.held()
	if car.net_puppet:
		held = car.net_horn # another player's horn, online
	if car.driver == null and car.ai_controls != null:
		held = car.ai_controls.get("horn") == true # a computer driver's horn (if it has one)
	if held and (car.tool != null or car.winch_line() != null) and Input.is_action_pressed("aux_out"):
		held = false # H is working the forks or the winch
	var air := _horn_kind == "air"
	if held:
		_horn_time += delta
		_horn_gain = move_toward(_horn_gain, 1.0, delta / (0.08 if air else 0.015))
	else:
		_horn_time = 0.0
		_horn_gain = move_toward(_horn_gain, 0.0, delta / (0.3 if air else 0.06))
	var pitch := _horn_pitch
	if air:
		# The trumpets come up to pitch as the air builds, and sag as it goes.
		pitch *= lerpf(0.9, 1.0, clampf(_horn_time / 0.2, 0.0, 1.0)) if held else lerpf(0.93, 1.0, _horn_gain)
	_drive_loop(_horn, _horn_gain, pitch, HORN_DB)


func _on_crashed(jolt: float) -> void:
	if _knock_cool > 0.0:
		return
	_knock_cool = 0.2
	var heavy := jolt > 10.0
	var s := _load_stream(DIR + "shared/knock_%s_%d.ogg" % ["heavy" if heavy else "light", randi_range(0, 2)], false)
	_oneshot(s, KNOCK_DB + linear_to_db(clampf(jolt / (16.0 if heavy else 9.0), 0.3, 1.0)), randf_range(0.9, 1.1))


func _on_bumped(strength: float) -> void:
	if _knock_cool > 0.0:
		return
	_knock_cool = 0.12
	var s := _load_stream(DIR + "shared/bump_%d.ogg" % randi_range(0, 2), false)
	_oneshot(s, BUMP_DB + linear_to_db(clampf(strength / 3.5, 0.25, 1.0)), randf_range(0.9, 1.1))


# --- inside or out ---------------------------------------------------------------------

## Is this the car the camera is following, and is it in the driver's seat?
## The player's car plays through the PlayerCar bus, which Sound muffles
## from the seat; the change eases in and out so it never clicks.
func _update_inside(delta: float) -> void:
	if _rig == null or not is_instance_valid(_rig):
		_rig = null
		var cam := get_viewport().get_camera_3d()
		var n: Node = cam
		while n != null and not (n is CameraRig):
			n = n.get_parent()
		_rig = n as CameraRig
	var mine := _rig != null and _rig.target == car and car.driver != null
	if mine != _mine:
		_mine = mine
		for p in get_children():
			if p is AudioStreamPlayer3D:
				(p as AudioStreamPlayer3D).bus = SoundSettings.CAR_BUS if mine else &"Master"
	var want := 1.0 if mine and _rig.cockpit else 0.0
	var was := _inside
	_inside = move_toward(_inside, want, delta / 0.2)
	var sound := get_node_or_null("/root/Sound")
	if (mine or was > 0.0) and sound != null:
		sound.call("set_interior", _inside if mine else 0.0)


# --- players -------------------------------------------------------------------------

func _player(stream: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = SoundSettings.CAR_BUS if _mine else &"Master"
	p.unit_size = 10.0
	p.max_distance = 220.0
	p.panning_strength = 0.6
	# No distance muffling: from the chase camera the car is right there,
	# and dulling the top end makes it sound far off.
	p.attenuation_filter_db = 0.0
	add_child(p)
	return p


## Keeps a looping player going while it's wanted, silent and stopped when not.
func _drive_loop(p: AudioStreamPlayer3D, gain: float, pitch: float, db: float) -> void:
	if p.stream == null:
		return
	if gain < 0.002:
		if p.playing:
			p.stop()
		return
	p.pitch_scale = pitch
	p.volume_db = db + linear_to_db(gain)
	if not p.playing:
		# Start each loop somewhere new, so two cars never sound in step.
		p.play(_loop_start(p))


func _oneshot(s: AudioStream, db: float, pitch: float) -> void:
	if s == null:
		return
	var best := _oneshots[0]
	for p in _oneshots:
		if not p.playing:
			best = p
			break
	best.stream = s
	best.volume_db = db
	best.pitch_scale = pitch
	best.play()


static func _load_stream(path: String, looped: bool) -> AudioStream:
	# (load() keeps one copy of each file, shared by every car.)
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path)
	if looped and s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s
