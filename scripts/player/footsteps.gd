class_name Footsteps
extends Node3D
## The player's footsteps: each time a foot comes down (HumanoidModel's
## `stepped`), what it lands on (GroundMap, from a ray down onto the
## collision) picks the sound: pavement (and anything built, a parkade's
## floor, a deck), grass, gravel, or soft ground (a field's clay, a bog,
## sand). Running lands harder than walking, and a foot shuffled back
## under you standing is barely there. The clips are
## tools/make_world_sounds.py's step_*.

const DIR := "res://sounds/world/"
const VARIANTS := 6
## dB walking, running, and a shuffle standing.
const WALK_DB := -17.0
const RUN_DB := -10.0
const SHUFFLE_DB := -27.0
## Each ground's own level on top (grass is soft, gravel crunches).
const GROUND_DB := {"pave": 0.0, "grass": -2.0, "gravel": 1.0, "soft": -1.0}
const SoundSettings := preload("res://scripts/autoload/sound.gd")

var player: PlayerController
## What the last step landed on (for tools).
var last_ground := ""
var steps := 0

var _clips := {} ## ground -> Array[AudioStream]
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0
var _ray := PhysicsRayQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()
var _last_clip := -1


func setup(p: PlayerController) -> void:
	player = p
	p.model.stepped.connect(_on_step)


func _ready() -> void:
	_rng.randomize()
	for g: String in GROUND_DB:
		var list: Array[AudioStream] = []
		for i in VARIANTS:
			var path := DIR + "step_%s_%d.ogg" % [g, i]
			if ResourceLoader.exists(path):
				list.append(load(path))
		_clips[g] = list
	for i in 3:
		var a := AudioStreamPlayer3D.new()
		a.bus = SoundSettings.OUTDOORS_BUS
		a.unit_size = 4.0
		a.max_distance = 40.0
		a.attenuation_filter_db = 0.0
		a.top_level = true
		add_child(a)
		_players.append(a)
	_ray.collision_mask = Layers.GROUND | Layers.SOLID | Layers.VEHICLES # (a truck's deck is a vehicle)


## Which of the step sounds a GroundMap kind gets.
static func ground_of(kind: int) -> String:
	match kind:
		GroundMap.GRAVEL:
			return "gravel"
		GroundMap.LAWN, GroundMap.ROUGH:
			return "grass"
		GroundMap.FIELD, GroundMap.WET, GroundMap.SAND:
			return "soft"
	return "pave"


func _on_step(_side: int, at: Vector3, run: float, shuffle: bool) -> void:
	if player == null or player.vehicle != null or player.passenger:
		return
	var base := player.global_position
	var foot := Vector3(at.x, base.y, at.z)
	_ray.from = foot + Vector3.UP * 0.6
	_ray.to = foot + Vector3.DOWN * 0.8
	_ray.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return # in the air (the player stands on a ray of their own, not on physics)
	var ground := ground_of(GroundMap.kind_of_hit(hit))
	foot = hit["position"]
	var list: Array = _clips.get(ground, [])
	if list.is_empty():
		return
	# Never the same clip twice running: a repeat is what gives a loop away.
	var k := _rng.randi() % list.size()
	if k == _last_clip and list.size() > 1:
		k = (k + 1) % list.size()
	_last_clip = k
	var a := _players[_next]
	_next = (_next + 1) % _players.size()
	a.stream = list[k]
	a.global_position = foot
	var db := lerpf(WALK_DB, RUN_DB, run) if not shuffle else SHUFFLE_DB
	a.volume_db = db + float(GROUND_DB[ground]) + _rng.randf_range(-1.5, 1.0)
	a.pitch_scale = _rng.randf_range(0.92, 1.06) * (1.0 + 0.04 * run)
	a.play()
	last_ground = ground
	steps += 1
