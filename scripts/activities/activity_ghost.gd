class_name ActivityGhost
extends Node3D
## Your best run, driven again beside you (docs/design.md section 8½,
## "Street runs"): a faded copy of the car you set it in, where you were at
## each moment of that run.
##
## Recording: `record(car, t)` ten times a second while a run is on keeps
## [t, x, y, z, qx, qy, qz, qw]; `save(id, model, paint)` writes it beside
## the save (user://ghosts/<id>.json), not in it: a minute's run is a few
## thousand numbers and the save is written whole every time.
##
## Playing: `play(id)` loads the best, and `at(t)` puts the ghost where it
## was at t (between samples, smoothly). Drawn as the parked-car mesh of
## its model (StreetProps._parked_mesh: already built for the town's
## parked cars, so nothing new in memory) in one MultiMesh of one, faded.
## It has no body: nothing touches it.

const DIR := "user://ghosts"
const EVERY := 0.1 ## s between samples
const FADE := 0.55 ## how see-through it is (0 solid)

var _samples: Array = [] ## recording: [t, x, y, z, qx, qy, qz, qw] each
var _last_t := -INF
var _play: Array = [] ## playing
var _mm: MultiMeshInstance3D
var _i := 0


static func path_for(id: String) -> String:
	return "%s/%s.json" % [DIR, id.validate_filename()]


## Starts a new recording.
func begin_recording() -> void:
	_samples.clear()
	_last_t = -INF


## Keeps where `car` is at `t` (s into the run), every EVERY seconds.
func record(car: Node3D, t: float) -> void:
	if t - _last_t < EVERY:
		return
	_last_t = t
	var p := car.global_position
	var q := car.global_basis.get_rotation_quaternion()
	_samples.append([snappedf(t, 0.001), snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01),
		snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001)])


## Writes the recording as the best for `id`, with the car it was in.
func save(id: String, model: String, paint: Color) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var f := FileAccess.open(path_for(id), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"model": model, "paint": paint.to_html(false), "samples": _samples}))
	f.close()


## Loads the best for `id` and shows it at its start. False if there's none.
func play(id: String) -> bool:
	stop()
	if not FileAccess.file_exists(path_for(id)):
		return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path_for(id))) != OK or not json.data is Dictionary:
		return false
	var d: Dictionary = json.data
	_play = d.get("samples", []) if d.get("samples", []) is Array else []
	if _play.size() < 2:
		_play = []
		return false
	var v := StreetProps.PARKED_MODELS.find(str(d.get("model", "")))
	if v < 0:
		v = 0
	if v >= StreetProps._parked.size():
		return false # no town (a studio, a test without props)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = StreetProps._parked_mesh(v)
	mm.instance_count = 1
	var paint := Color.from_string(str(d.get("paint", "")), Color(0.8, 0.8, 0.8))
	mm.set_instance_custom_data(0, Color(paint.r, paint.g, paint.b, 1.0))
	_mm = MultiMeshInstance3D.new()
	_mm.name = "Ghost"
	_mm.multimesh = mm
	_mm.transparency = FADE
	_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mm)
	_i = 0
	at(0.0)
	return true


## Puts the ghost where it was `t` seconds into its run (and hides it
## after its finish).
func at(t: float) -> void:
	if _mm == null or _play.is_empty():
		return
	if t < float(_play[_i][0]):
		_i = 0
	while _i < _play.size() - 2 and float(_play[_i + 1][0]) <= t:
		_i += 1
	var a: Array = _play[_i]
	var b: Array = _play[mini(_i + 1, _play.size() - 1)]
	var span := float(b[0]) - float(a[0])
	var f := clampf((t - float(a[0])) / span, 0.0, 1.0) if span > 0.0 else 0.0
	var pa := Vector3(float(a[1]), float(a[2]), float(a[3]))
	var pb := Vector3(float(b[1]), float(b[2]), float(b[3]))
	var qa := Quaternion(float(a[4]), float(a[5]), float(a[6]), float(a[7])).normalized()
	var qb := Quaternion(float(b[4]), float(b[5]), float(b[6]), float(b[7])).normalized()
	_mm.multimesh.set_instance_transform(0, Transform3D(Basis(qa.slerp(qb, f)), pa.lerp(pb, f)))
	_mm.visible = t <= float(_play[-1][0]) + 1.0


func stop() -> void:
	if _mm != null:
		_mm.queue_free()
		_mm = null
	_play = []


func is_playing() -> bool:
	return _mm != null
