class_name WorldAmbience
extends Node3D
## What the town sounds like where you are: the air, the harbour, the
## trees, the town's hum, and everything living in it.
##
## Beds. Five stereo loops (tools/make_world_sounds.py) play all the time,
## each as loud as what's around the listener calls for, from the ambience
## map (data/ambience.json and .bin, tools/make_ambience_map.py): how much
## harbour, trees, open grass and town there is within a hundred metres or so, baked
## on a 10 m grid. So the waterfront is waves and gulls, Victoria Park is
## leaves and birds, downtown is the hum of far traffic and rooftop fans,
## and a field out past the bypass is crickets.
##
## Living things, placed. Songbirds sit in the trees round you, a few at a
## time, each in its own spot singing its own song every so often (a robin
## that sings keeps singing from the same tree), and are replaced as you
## move on. Gulls call over the water (and over downtown: it's
## Charlottetown), crows caw from high up, a dog barks behind the houses, a
## car door shuts a block away, someone toots a horn. Each is a 3D sound
## where it happens, so it comes from somewhere.
##
## Church bells ring the hour (GameClock), from every church within reach,
## each a little out of step with the others, as real ones are.
##
## The crossings. A signalled junction you're near sounds its walk signal
## the way Canadian towns mostly do (TAC's guide): a cuckoo while the walk's
## on north-south, a chirp east-west, and a locator tock, once a second,
## the rest of the time. It follows TrafficSignal's clock, so it's right
## whether or not the junction's lamps are built.
##
## All of it plays on Sound's Outdoors and Ambience buses: a little echo
## off the buildings, and muffled in a car (Sound.set_muffle).

const DIR := "res://sounds/world/"
const MAP_JSON := "res://data/ambience.json"
const MAP_BIN := "res://data/ambience.bin"
const SoundSettings := preload("res://scripts/autoload/sound.gd")

## The beds: loudest level (dB). How loud each is now is _bed_levels().
const BED_DB := {"breeze": -22.0, "leaves": -21.0, "harbour": -16.0, "town": -19.0, "field": -25.0}
## How quickly the beds follow the listener (s to get most of the way).
const BED_FOLLOW := 2.5
## Where round the listener the map is read (m): here and a ring this far off.
const LISTEN_RING := 45.0

## Songbirds: name, variants, level (dB, they're not all as loud as each
## other), how common (a share), and how much keener in the morning.
const SONGBIRDS := [
	["chickadee", 3, -12.0, 1.0, 1.0],
	["chickadee_call", 2, -8.0, 0.6, 1.0],
	["whitethroat", 2, -15.0, 0.5, 1.8],
	["robin", 3, -13.0, 1.0, 2.0],
	["song_sparrow", 2, -13.0, 0.7, 1.5],
	["goldfinch", 2, -14.0, 0.6, 1.0],
]
## How many birds sing round you in the greenest park, and how often each
## sings (s between songs, shortest and longest).
const SINGERS := 4
const SING_EVERY := Vector2(5.0, 16.0)
## m: a singer is placed this far off, and is gone once you're past this.
const SINGER_NEAR := 14.0
const SINGER_FAR := 75.0
const SINGER_GONE := 110.0

## Everything else placed: name (in DIR; variants), variants, level (dB),
## how many a minute at most, what calls it up (water, green, built: a
## weight on each of water, trees, open ground and built), how far off (m), how high (m above the ground), how
## loud at a metre (unit_size).
const CALLS := [
	{"name": "gull", "n": 4, "db": -6.0, "rate": 7.0, "w": Vector4(1.0, 0.0, 0.0, 0.2), "far": Vector2(25, 160), "up": Vector2(8, 25), "unit": 14.0},
	{"name": "crow", "n": 3, "db": -6.0, "rate": 2.0, "w": Vector4(0.0, 0.5, 0.2, 0.35), "far": Vector2(40, 170), "up": Vector2(10, 18), "unit": 14.0},
	{"name": "dog", "n": 3, "db": -8.0, "rate": 1.2, "w": Vector4(0.0, 0.3, 0.3, 0.5), "far": Vector2(60, 200), "up": Vector2(0.5, 0.8), "unit": 14.0, "yards": true},
	{"name": "door", "n": 3, "db": -6.0, "rate": 2.5, "w": Vector4(0.0, 0.0, 0.0, 1.0), "far": Vector2(25, 110), "up": Vector2(0.8, 1.0), "unit": 8.0},
	{"name": "horn_far", "n": 3, "db": -10.0, "rate": 0.8, "w": Vector4(0.0, 0.0, 0.0, 1.0), "far": Vector2(90, 260), "up": Vector2(1.0, 1.2), "unit": 20.0},
]

## Bells: how far off one's heard (m), seconds between strokes, and how
## out of step two churches can be (s).
const BELL_REACH := 1800.0
const BELL_EVERY := 2.8
const BELL_SKEW := 4.0

## The crossings: heard within this (m); the walk's on for this long at
## the start of each green (s), the cuckoo or chirp every so often.
const CROSSING_REACH := 45.0
const WALK_TIME := 7.0
const CUCKOO_EVERY := 1.35
const CHIRP_EVERY := 1.0
const TOCK_EVERY := 1.0

var world: WorldBuilder
var player: PlayerController
## What's round the listener now (water, trees, open ground, built), smoothed.
var around := Vector4.ZERO
## For tools: nothing is placed or rung, only the beds follow (ambience_check.gd).
var quiet := false

var _w := 0
var _h := 0
var _cell := 10.0
var _origin := Vector2.ZERO
var _map := PackedByteArray()
var _churches: Array = []
var _beds := {} ## name -> AudioStreamPlayer
var _pool: Array[AudioStreamPlayer3D] = []
var _bells: Array[AudioStreamPlayer3D] = []
var _streams := {} ## path -> AudioStream
var _singers: Array = [] ## [{pos, kind, next}]
var _next_call := {} ## name -> seconds until it may come up again
var _last_hour := -1
var _tolls: Array = [] ## [{at (s from now), church}]
var _crossing: AudioStreamPlayer3D
var _crossing_nid := ""
var _crossing_t := 0.0
var _crossing_scan := 0.0
var _rng := RandomNumberGenerator.new()
var _started := false


func setup(w: WorldBuilder, p: PlayerController) -> void:
	world = w
	player = p


func _ready() -> void:
	_rng.randomize()
	_load_map()
	for bed: String in BED_DB:
		var a := AudioStreamPlayer.new()
		a.name = "Bed_" + bed
		a.stream = _stream("bed_" + bed, true)
		a.bus = SoundSettings.AMBIENCE_BUS
		a.volume_db = -80.0
		add_child(a)
		_beds[bed] = a
	for i in 8:
		_pool.append(_player3d("Call%d" % i, 12.0, 450.0))
	for i in 3:
		_bells.append(_player3d("Bell%d" % i, 160.0, BELL_REACH + 200.0))
	_crossing = _player3d("Crossing", 2.5, CROSSING_REACH + 20.0)
	for c: Dictionary in CALLS:
		_next_call[c["name"]] = _rng.randf_range(2.0, 20.0)


func _load_map() -> void:
	if not FileAccess.file_exists(MAP_JSON) or not FileAccess.file_exists(MAP_BIN):
		push_warning("WorldAmbience: no ambience map (tools/make_ambience_map.py)")
		return
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_JSON))
	_w = int(meta["width"])
	_h = int(meta["height"])
	_cell = float(meta["cell"])
	_origin = Vector2(float(meta["origin_x"]), float(meta["origin_z"]))
	_churches = meta.get("churches", [])
	var packed := FileAccess.get_file_as_bytes(MAP_BIN)
	_map = packed.decompress(_w * _h * 4, FileAccess.COMPRESSION_DEFLATE)
	if _map.size() != _w * _h * 4:
		push_warning("WorldAmbience: the ambience map is the wrong size")
		_map = PackedByteArray()


## What's round a spot (water, trees, open ground, built), each 0..1, from
## the map.
func sample(x: float, z: float) -> Vector4:
	if _map.is_empty():
		return Vector4(0.0, 0.3, 0.2, 0.3)
	var fx := clampf((x - _origin.x) / _cell - 0.5, 0.0, _w - 1.001)
	var fz := clampf((z - _origin.y) / _cell - 0.5, 0.0, _h - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := _cell_at(ix, iz).lerp(_cell_at(ix + 1, iz), tx)
	var b := _cell_at(ix, iz + 1).lerp(_cell_at(ix + 1, iz + 1), tx)
	return a.lerp(b, tz)


func _cell_at(ix: int, iz: int) -> Vector4:
	var i := (iz * _w + ix) * 4
	return Vector4(_map[i], _map[i + 1], _map[i + 2], _map[i + 3]) / 255.0


## What's round the listener: here, and a ring round them (sound carries).
func around_at(p: Vector3) -> Vector4:
	var s := sample(p.x, p.z) * 2.0
	for k in 6:
		var d := Vector2.from_angle(TAU * k / 6.0) * LISTEN_RING
		s += sample(p.x + d.x, p.z + d.y)
	return s / 8.0


## How loud each bed is (0..1) for what's round the listener.
static func bed_levels(a: Vector4, hour: float) -> Dictionary:
	var water := a.x
	var trees := a.y
	var open := a.z
	var built := a.w
	# Crickets are an afternoon sound, and a field's, not a lawn's in town.
	var afternoon := smoothstep(11.0, 15.0, hour)
	return {
		"breeze": clampf(0.35 + 0.45 * water + 0.25 * (1.0 - built), 0.0, 1.0),
		"leaves": clampf(trees * (1.0 - 0.5 * water), 0.0, 1.0),
		"harbour": clampf(pow(water, 0.8), 0.0, 1.0),
		"town": clampf(0.12 + 0.88 * built, 0.0, 1.0),
		"field": clampf(open * (1.0 - built) * (1.0 - water) * (0.35 + 0.65 * afternoon) * 1.4, 0.0, 1.0),
	}


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var now := around_at(at)
	if not _started:
		around = now
		for bed: String in _beds:
			var a: AudioStreamPlayer = _beds[bed]
			if a.stream != null:
				# Start each somewhere new: the loops never line up.
				a.play(_rng.randf() * a.stream.get_length())
		_started = true
	else:
		around = around.lerp(now, 1.0 - exp(-delta / BED_FOLLOW))
	var hour := GameClock.hour()
	var levels := bed_levels(around, hour)
	for bed: String in _beds:
		var g: float = levels[bed]
		(_beds[bed] as AudioStreamPlayer).volume_db = float(BED_DB[bed]) + linear_to_db(maxf(g, 0.001))
	_update_muffle()
	if quiet:
		return
	_update_singers(delta, at, hour)
	_update_calls(delta, at)
	_update_bells(delta, at, hour)
	_update_crossing(delta, at)


## In a vehicle the town's held back a little (the engine's the thing),
## and from the driver's seat it's muffled by the body, as the car is.
func _update_muffle() -> void:
	var snd := get_node_or_null("/root/Sound")
	if snd == null:
		return
	var inside := 0.0
	if player != null and player.vehicle != null:
		inside = lerpf(0.2, 1.0, float(snd.interior))
	snd.set_muffle(inside)


# --- songbirds ------------------------------------------------------------------------------

func _update_singers(delta: float, at: Vector3, hour: float) -> void:
	for i in range(_singers.size() - 1, -1, -1):
		var s: Dictionary = _singers[i]
		var d := Vector2(s["pos"].x - at.x, s["pos"].z - at.z).length()
		if d > SINGER_GONE:
			_singers.remove_at(i)
			continue
		s["next"] = float(s["next"]) - delta
		if float(s["next"]) <= 0.0:
			var bird: Array = SONGBIRDS[s["kind"]]
			_play(_variant(bird[0], bird[1]), s["pos"], float(bird[2]) + float(s["db"]), 5.0, float(s["pitch"]))
			# The morning chorus: they sing more often early on.
			var keen := lerpf(float(bird[4]), 1.0, smoothstep(8.0, 11.0, hour))
			s["next"] = _rng.randf_range(SING_EVERY.x, SING_EVERY.y) / keen
	var want := roundi(SINGERS * clampf(around.y * 1.15 + around.z * 0.3 - around.w * 0.3, 0.0, 1.0))
	if _singers.size() < want:
		var spot := _pick_spot(at, SINGER_NEAR, SINGER_FAR, 1, 5)
		if spot.y > 0.2:
			_singers.append({
				"pos": _at_height(Vector2(spot.x, spot.z), _rng.randf_range(3.0, 9.0)),
				"kind": _pick_bird(hour),
				"next": _rng.randf_range(0.5, 6.0),
				"db": _rng.randf_range(-4.0, 0.0),
				"pitch": _rng.randf_range(0.96, 1.04),
			})
	elif _singers.size() > want + 1:
		_singers.pop_front()


func _pick_bird(hour: float) -> int:
	var total := 0.0
	var morning := 1.0 - smoothstep(8.0, 11.0, hour)
	for b: Array in SONGBIRDS:
		total += float(b[3]) * lerpf(1.0, float(b[4]), morning)
	var r := _rng.randf() * total
	for i in SONGBIRDS.size():
		var b: Array = SONGBIRDS[i]
		r -= float(b[3]) * lerpf(1.0, float(b[4]), morning)
		if r <= 0.0:
			return i
	return 0


## The best of a few random spots round `at` for one layer of the map
## (0 water, 1 trees, 2 open ground, 3 built): Vector3(x, how much of it, z).
func _pick_spot(at: Vector3, near: float, far: float, layer: int, tries: int) -> Vector3:
	var best := Vector3(at.x, -1.0, at.z)
	for k in tries:
		var d := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(near, far)
		var s := sample(at.x + d.x, at.z + d.y)
		var v := s[layer]
		if v > best.y:
			best = Vector3(at.x + d.x, v, at.z + d.y)
	return best


# --- everything else ------------------------------------------------------------------------

func _update_calls(delta: float, at: Vector3) -> void:
	for c: Dictionary in CALLS:
		var n: String = c["name"]
		_next_call[n] = float(_next_call[n]) - delta
		if float(_next_call[n]) > 0.0:
			continue
		var w: Vector4 = c["w"]
		var how := clampf(around.dot(w), 0.0, 1.0)
		if c.get("yards", false):
			# Dogs are in yards: houses and gardens, not downtown or the woods.
			how = clampf(4.0 * (around.y + around.z) * around.w, 0.0, 1.0) * (1.0 - around.x)
		var rate := float(c["rate"]) * how # a minute
		# The wait to the next one, random as a real town's (a Poisson wait).
		_next_call[n] = -log(maxf(_rng.randf(), 0.001)) * 60.0 / maxf(rate, 0.05)
		if rate < 0.05:
			continue
		var far: Vector2 = c["far"]
		var layer := w.max_axis_index()
		var spot := _pick_spot(at, far.x, far.y, layer, 4)
		var up: Vector2 = c["up"]
		var pos := Vector3(spot.x, 0.0, spot.z)
		pos.y = (Terrain.WATER_Y if layer == 0 and spot.y > 0.6 else _ground(spot.x, spot.z)) + _rng.randf_range(up.x, up.y)
		_play(_variant(n, int(c["n"])), pos, float(c["db"]) + _rng.randf_range(-3.0, 0.0), float(c["unit"]), _rng.randf_range(0.94, 1.06))


# --- bells ----------------------------------------------------------------------------------

func _update_bells(delta: float, at: Vector3, hour: float) -> void:
	var h := floori(hour + 0.0001)
	if _last_hour < 0:
		_last_hour = h
	elif h != _last_hour:
		_last_hour = h
		ring_hour(at, h)
	for i in range(_tolls.size() - 1, -1, -1):
		var t: Dictionary = _tolls[i]
		t["at"] = float(t["at"]) - delta
		if float(t["at"]) <= 0.0:
			var c: Dictionary = t["church"]
			var p := _at_height(Vector2(float(c["x"]), float(c["z"])), 22.0)
			var best := _bells[0]
			for b in _bells:
				if not b.playing:
					best = b
					break
			best.stream = _stream("bell_big" if c.get("big", false) else "bell_small", false)
			best.global_position = p
			best.volume_db = -2.0 if c.get("big", false) else -5.0
			best.pitch_scale = float(t["pitch"])
			best.play()
			_tolls.remove_at(i)


## Rings `hour` (as a clock strikes: one to twelve) from every church in reach.
func ring_hour(at: Vector3, hour: int) -> void:
	var strokes := (hour - 1) % 12 + 1
	var near: Array = []
	for c: Dictionary in _churches:
		var d := Vector2(float(c["x"]) - at.x, float(c["z"]) - at.z).length()
		if d < BELL_REACH:
			near.append([d, c])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# The nearest three: more is a wash, and three is already a town.
	for k in mini(3, near.size()):
		var c: Dictionary = near[k][1]
		var skew := _rng.randf_range(0.0, BELL_SKEW) if k > 0 else 0.0
		var pitch := 1.0 + (hash(str(c["x"])) % 7 - 3) * 0.02 # each church its own bell
		for s in strokes:
			_tolls.append({"at": skew + s * BELL_EVERY * _rng.randf_range(0.98, 1.02), "church": c, "pitch": pitch})


# --- crossings ------------------------------------------------------------------------------

func _update_crossing(delta: float, at: Vector3) -> void:
	if world == null or world.network == null:
		return
	_crossing_scan -= delta
	if _crossing_scan <= 0.0:
		_crossing_scan = 0.5
		var best := ""
		var best_d := CROSSING_REACH
		for nid: String in world.network.signal_nodes:
			var c: Vector2 = world.network.nodes[nid]
			var d := c.distance_to(Vector2(at.x, at.z))
			if d < best_d:
				best_d = d
				best = nid
		if best != _crossing_nid:
			_crossing_nid = best
			if best != "":
				var c: Vector2 = world.network.nodes[best]
				_crossing.global_position = _at_height(c, 2.6)
	if _crossing_nid == "":
		return
	_crossing_t -= delta
	if _crossing_t > 0.0:
		return
	var walk := crossing_walk(_crossing_nid)
	if walk == 1:
		_play_crossing("crossing_cuckoo", -10.0)
		_crossing_t = CUCKOO_EVERY
	elif walk == 0:
		_play_crossing("crossing_chirp", -10.0)
		_crossing_t = CHIRP_EVERY
	else:
		_play_crossing("crossing_tock", -14.0)
		_crossing_t = TOCK_EVERY


## Which way the walk's on at junction `nid`: 0 east-west (with phase 0's
## green), 1 north-south, -1 neither (the locator tock).
static func crossing_walk(nid: String) -> int:
	var half := TrafficSignal.GREEN_TIME + TrafficSignal.AMBER_TIME + TrafficSignal.ALL_RED_TIME
	var t := fposmod(TrafficSignal.clock + TrafficSignal.offset_of(nid), half * 2.0)
	for phase in 2:
		var local := t - half * phase
		if local >= 0.0 and local < WALK_TIME:
			return phase
	return -1


func _play_crossing(clip: String, db: float) -> void:
	_crossing.stream = _stream(clip, false)
	_crossing.volume_db = db
	_crossing.pitch_scale = 1.0
	_crossing.play()


# --- helpers --------------------------------------------------------------------------------

func _player3d(n: String, unit: float, reach: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.name = n
	p.bus = SoundSettings.OUTDOORS_BUS
	p.unit_size = unit
	p.max_distance = reach
	p.panning_strength = 0.8
	# The air takes the top off far sounds.
	p.attenuation_filter_cutoff_hz = 7000.0
	p.attenuation_filter_db = -18.0
	p.top_level = true
	add_child(p)
	return p


func _play(s: AudioStream, pos: Vector3, db: float, unit: float, pitch: float) -> void:
	if s == null:
		return
	var best: AudioStreamPlayer3D = null
	for p in _pool:
		if not p.playing:
			best = p
			break
	if best == null:
		return # a busy moment: let this one go
	best.stream = s
	best.global_position = pos
	best.unit_size = unit
	best.volume_db = db
	best.pitch_scale = pitch
	best.play()


func _variant(n: String, count: int) -> AudioStream:
	return _stream(n if count <= 1 else "%s_%d" % [n, _rng.randi() % count], false)


func _stream(n: String, looped: bool) -> AudioStream:
	var path := DIR + n + ".ogg"
	if _streams.has(path):
		return _streams[path]
	var s: AudioStream = null
	if ResourceLoader.exists(path):
		s = load(path)
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = looped
	_streams[path] = s
	return s


func _ground(x: float, z: float) -> float:
	if world == null or world.terrain == null:
		return 0.0
	return maxf(world.terrain.height_at(x, z), Terrain.WATER_Y)


func _at_height(p: Vector2, up: float) -> Vector3:
	return Vector3(p.x, _ground(p.x, p.y) + up, p.y)
