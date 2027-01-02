class_name OnlineParked
extends Node3D
## Everyone else's cars left on the street, drawn in this game's town
## (docs/persistent_town.md, step 3): the server keeps where each one is
## (OnlineTown, Online.town_cars), whether its owner's on or not, and this
## puts the ones near you there: locked, solid, on their handbrakes, held
## where they stand like another player's parked car (OnlineRemote.parked),
## so a bump doesn't move one here and not in everyone else's town.
##
## Not drawn: ours (OwnedCars has those), one whose owner's in town and in
## it or just out of it (their OnlineRemote has that one), and one that
## would stand inside another car (everyone's first car waits at the same
## spot, so a dozen players who never moved theirs have a dozen there).
## Made by OnlineWorld.

## Cars nearer than this are drawn (m), and let go past HIDE.
const SHOW := 250.0
const HIDE := 300.0
## The most drawn at once, nearest first.
const MOST := 24
## Seconds between looking again.
const EVERY := 0.5

## key -> Car drawn.
var shown := {}
## key -> msec: one that stood inside another car, not tried again till then.
var _blocked := {}
const BLOCKED_MS := 5000
var _t := 0.0
var _net: Node


func _ready() -> void:
	name = "OnlineParked"
	_net = OnlineState.net()
	_net.town_changed.connect(func() -> void: _t = EVERY)


func _physics_process(delta: float) -> void:
	_t += delta
	if _t < EVERY:
		return
	_t = 0.0
	var main := get_tree().current_scene
	var p: Variant = main.get("player") if main != null else null
	var town: Dictionary = _net.town_cars if _net != null else {}
	if not p is Node3D or town.is_empty():
		_clear()
		return
	var here := (p as Node3D).global_position
	var theirs := _in_use()
	# The ones to draw: near, not ours, not in use, nearest first.
	var near: Array = []
	for k: String in town:
		var e: Dictionary = town[k]
		if str(e.get("o", "")) == str(_net.my_oid) or theirs.has("%s|%s" % [e.get("o", ""), e.get("pl", "")]):
			continue
		var d := here.distance_to(_at(e).origin)
		if d < (HIDE if shown.has(k) else SHOW):
			near.append([d, k])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var keep := {}
	for i in mini(near.size(), MOST):
		keep[near[i][1]] = true
	for k: String in shown.keys():
		var c: Car = shown[k]
		var e: Dictionary = town.get(k, {})
		if not keep.has(k) or not is_instance_valid(c) or e.is_empty() or c.get_meta("entry", {}) != e or _squeezed(c):
			_drop(k)
	var now := Time.get_ticks_msec()
	for k: String in keep:
		if not shown.has(k) and now >= int(_blocked.get(k, 0)):
			_blocked.erase(k)
			_draw(town[k])


## "<owner>|<plate>" of every car another player in town is in or just got
## out of: their OnlineRemote draws those.
func _in_use() -> Dictionary:
	var out := {}
	var ow := get_parent() as OnlineWorld
	if ow == null:
		return out
	for id: int in ow.remotes:
		var r: OnlineRemote = ow.remotes[id]
		var oid := str(r.info.get("oid", ""))
		for c: Car in [r.car, r.parked]:
			if c != null and is_instance_valid(c):
				out["%s|%s" % [oid, c.plate]] = true
	return out


static func _at(e: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(e.get("yaw", 0.0))), Vector3(float(e.get("x", 0.0)), float(e.get("y", 0.0)), float(e.get("z", 0.0))))


func _draw(e: Dictionary) -> void:
	var xf := _at(e)
	var car := Car.new()
	var m := str(e.get("m", "civique"))
	car.model_id = m if CarModels.has_model(m) else "civique"
	car.paint = Color.from_string(str(e.get("p", "808080")), Color(0.5, 0.5, 0.5))
	car.plate = str(e.get("pl", "")).left(8)
	var parts: Array[String] = []
	for part: Variant in e.get("parts", []):
		parts.append(str(part))
	car.parts = parts
	car.name = "Parked_%s" % str(e["k"]).replace("/", "_")
	car.owner_id = "parked:%s" % e.get("o", "") # locked to everyone else (Car.owner_id)
	car.net_puppet = true
	car.set_meta("entry", e)
	car.position = xf.origin # (placed before it's in the town, so it's built there)
	car.basis = xf.basis
	add_child(car)
	car.global_transform = xf
	car.reset_physics_interpolation()
	# Something already there (a car of this town's, or one just drawn):
	# not this one, then.
	for c: Car in Car.all:
		if c != car and c.is_inside_tree() and _overlap(car, c):
			car.queue_free()
			_blocked[str(e["k"])] = Time.get_ticks_msec() + BLOCKED_MS
			return
	car.set_rail(true)
	car.driver = null
	car.handbrake_on = true
	car.net_show(0.0, 1, 0.0, 0.0, 0.0, 0.0, false)
	shown[str(e["k"])] = car


## Another car's come to be inside this one (brought round by a valet, say,
## or put back where it's kept): this one goes, not that.
func _squeezed(car: Car) -> bool:
	for c: Car in Car.all:
		if c != car and not c.net_puppet and c.is_inside_tree() and _overlap(car, c):
			return true
	return false


## Two cars standing in each other (by more than a bump: their plans
## shrunk by OVERLAP_IN on every side still cross).
const OVERLAP_IN := 0.35

static func _overlap(a: Car, b: Car) -> bool:
	if absf(a.global_position.y - b.global_position.y) > 3.0:
		return false
	if a.global_position.distance_to(b.global_position) > 12.0:
		return false
	return not Geometry2D.intersect_polygons(_plan(a), _plan(b)).is_empty()


static func _plan(c: Car) -> PackedVector2Array:
	var hl := maxf(0.2, float(c.shape.get("length", 4.6)) * 0.5 - OVERLAP_IN)
	var hw := maxf(0.2, float(c.shape.get("width", 1.8)) * 0.5 - OVERLAP_IN)
	var out := PackedVector2Array()
	for k: Vector2 in [Vector2(-hw, -hl), Vector2(hw, -hl), Vector2(hw, hl), Vector2(-hw, hl)]:
		var p := c.global_transform * Vector3(k.x, 0.0, k.y)
		out.append(Vector2(p.x, p.z))
	return out


func _drop(k: String) -> void:
	var c: Variant = shown.get(k)
	shown.erase(k)
	if c != null and is_instance_valid(c):
		(c as Car).queue_free()


func _clear() -> void:
	for k: String in shown.keys():
		_drop(k)
