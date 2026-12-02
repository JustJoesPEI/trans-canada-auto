class_name RecoveryJobs
extends RefCounted
## Delayed & Lost's recoveries: somebody's car stuck off the road, and you
## sent to get it out (docs/design.md: "towing someone out of a field").
## Offered at the dispatch window once you've done a couple of tows
## (DelayedLost.LICENCES "recovery"); the yard lends what each needs.
##
##   field   bogged in a field, a bog or the sand, 10 to 24 m off the
##           street: the yard lends a four-by-four (KINDS "field" truck)
##           and you strap it out (or winch it, the Rammer has one), back
##           onto the pavement. Drive in too far and you're the next job.
##   ramp    went off a ramp or the edge of the road and dug in 5 to 10 m
##           out: the rollback winches it up its deck from the road and
##           brings it in, as a tow does, only harder to reach.
##
## Where: a spot on soft ground (GroundMap FIELD, WET, SAND) beside a
## street, found from the ground maps the town is built with, so it's
## really mud where the car sits. The car is put there dug in (Car._sink)
## and won't start; its driver waits beside it with a line over their head
## and gets out of the way once you're there. Pay: by the distance, the
## time and the knocks the car takes on its way out (DelayedLost's tow
## condition).

const SOFT := [GroundMap.FIELD, GroundMap.WET, GroundMap.SAND]
## How firm ground has to be to count as out (GroundMap "soft" up to this:
## pavement, gravel; not lawn, where a car this dug in would sink again).
const OUT_KINDS := [GroundMap.PAVED, GroundMap.GRAVEL]
const KINDS := {
	"field": {"truck": "rammer", "off": [10.0, 24.0], "sink": 0.17},
	"ramp": {"truck": "rollback", "off": [5.0, 10.0], "sink": 0.12},
}
## Clients by kind: who, and their line (docs/voice.md: dry, local, aimed up).
const LINES := {
	"field": [
		["Tyler, 19", "The jump at the end of the field looked smaller from the road."],
		["Doreen", "The GPS said it was a road. The GPS is not from here."],
		["Kyle", "It's four-wheel drive. Only two of them were trying."],
		["Mrs. Arsenault", "My husband said \"watch this\". I watched."],
		["Garth", "Came for the potatoes. Staying, apparently."],
		["Brandon", "I've got a lift kit. It's on order."],
	],
	"ramp": [
		["Kayleigh J.", "Landed it. Then landed it again, there."],
		["Dustin", "Somebody left a ramp on the shoulder. It was me. Last week."],
		["Lorne P.", "In my defence, the sign said nothing about ramps."],
		["Shawn", "Tell Mom it was a moose."],
	],
}
## The stuck drivers' looks (MissionPerson), one each, by key.
const LOOKS := [
	{"body": "man", "skin": Color(0.86, 0.7, 0.6), "hair": Color(0.32, 0.22, 0.14), "hair_style": 2, "height": 1.8, "build": 0.95,
		"outfit": {"hat": {"kind": "cap", "color": Color(0.1, 0.1, 0.12)}, "top": {"kind": "hoodie", "color": Color(0.55, 0.12, 0.1)},
			"bottom": {"kind": "jeans", "color": Color(0.18, 0.22, 0.3)}, "shoes": {"kind": "sneakers", "color": Color(0.9, 0.9, 0.88)}}},
	{"body": "woman", "skin": Color(0.8, 0.62, 0.5), "hair": Color(0.55, 0.45, 0.35), "hair_style": 1, "height": 1.65, "build": 1.05,
		"outfit": {"top": {"kind": "jacket", "color": Color(0.2, 0.32, 0.3)}, "bottom": {"kind": "jeans", "color": Color(0.22, 0.24, 0.3)},
			"shoes": {"kind": "boots", "color": Color(0.25, 0.16, 0.1)}}},
	{"body": "man", "facial_hair": "beard", "skin": Color(0.62, 0.45, 0.33), "hair": Color(0.1, 0.08, 0.07), "hair_style": 0, "height": 1.76, "build": 1.2,
		"outfit": {"top": {"kind": "flannel", "color": Color(0.5, 0.12, 0.1)}, "bottom": {"kind": "trousers", "color": Color(0.3, 0.26, 0.2)},
			"shoes": {"kind": "boots", "color": Color(0.2, 0.14, 0.09)}}},
]

var dl: DelayedLost
var _maps := {} ## chunk key -> GroundMap


func _init(owner: DelayedLost) -> void:
	dl = owner


## Recovery jobs on offer near `near`.
func offers(near: Vector3, n: int) -> Array:
	var out: Array = []
	for i in n:
		var kind := "field" if randf() < 0.6 else "ramp"
		var spot := find_spot(Vector2(near.x, near.z), 300.0, 2600.0, KINDS[kind]["off"])
		if spot.is_empty():
			continue
		out.append(job(kind, spot))
	return out


## Somewhere soft beside a street, `off` metres (min, max) out from its
## edge, `min_m` to `max_m` from `near`: {"pos": Vector2, "road": the
## nearest point of the street's edge, "along": the street's way there,
## "street": its name}, or {} if none turned up.
func find_spot(near: Vector2, min_m: float, max_m: float, off: Array) -> Dictionary:
	var w := dl.economy.world if dl.economy != null else null
	if w == null or w.network == null or w.data == null:
		return {}
	var edges: Array = w.network.edges
	if edges.is_empty():
		return {}
	for attempt in 1500:
		var e: RoadNetwork.RoadEdge = edges.pick_random()
		if e.minor or e.bridge or e.roundabout or e.is_highway() or e.length < 30.0 or e.name == "" or e.points.size() < 2:
			continue
		var k := randi() % (e.points.size() - 1)
		var a := e.points[k]
		var b := e.points[k + 1]
		var p := a.lerp(b, randf_range(0.2, 0.8))
		if p.distance_to(near) < min_m or p.distance_to(near) > max_m:
			continue
		var along := (b - a).normalized()
		var side := 1.0 if randf() < 0.5 else -1.0
		var out := Vector2(-along.y, along.x) * side
		var edge := e.half_width + e.walk(1 if side > 0.0 else -1) + e.shoulder
		var q := p + out * (edge + randf_range(float(off[0]), float(off[1])))
		if not _soft_round(w, q, along):
			continue
		return {"pos": q, "road": p + out * maxf(0.0, e.half_width - 1.6), "along": along, "street": e.name}
	return {}


## Soft ground right round a car's footprint at `q`.
func _soft_round(w: Node, q: Vector2, along: Vector2) -> bool:
	var across := Vector2(-along.y, along.x)
	for o: Vector2 in [Vector2.ZERO, along * 3.0, -along * 3.0, across * 2.0, -across * 2.0]:
		if not SOFT.has(_kind_at(w, q + o)):
			return false
	return true


func _kind_at(w: Node, p: Vector2) -> int:
	var size: float = w.data.chunk_size
	var cx := floori(p.x / size)
	var cz := floori(p.y / size)
	var key := StreetData.chunk_key(cx, cz)
	if not _maps.has(key):
		_maps[key] = GroundMap.load_chunk(w.data.city_dir, key, Rect2(Vector2(cx, cz) * size, Vector2.ONE * size))
	return (_maps[key] as GroundMap).kind_at(p.x, p.y)


## A recovery of `kind` at `spot` (find_spot).
func job(kind: String, spot: Dictionary) -> Dictionary:
	var model: String = DelayedLost.TOW_CARS.pick_random()
	if not CarModels.has_model(model):
		model = "civique"
	var car_name := CarModels.full_name(model)
	var who: Array = (LINES[kind] as Array).pick_random()
	var g: Vector2 = spot["pos"]
	var at := Vector3(g.x, 0.0, g.y)
	var road: Vector2 = spot["road"]
	var road_at := Vector3(road.x, 0.0, road.y)
	var yard := dl.yard.origin
	var dist := Vector2(yard.x, yard.z).distance_to(g) * (2.0 if kind == "ramp" else 1.0)
	var pay := clampi(roundi((520.0 + dist * 0.3) / 10.0) * 10, 600, 1500)
	var truck := str(KINDS[kind]["truck"])
	var street := str(spot["street"])
	var data := {"model": model, "kind": kind, "spot": g, "along": spot["along"], "knocks": 0.0, "look": randi() % LOOKS.size()}
	var j := {
		"kind": "recovery", "company": DelayedLost.COMPANY, "truck": truck, "client": who[0], "line": who[1],
		"pay": pay, "gps": "route", "data": data, "prepare": _prepare,
		"estimate": 260.0 + dist / 8.0,
		"condition": func(jj: Dictionary) -> float:
			return clampf(1.0 - float(jj["data"].get("knocks", 0.0)), 0.4, 1.0),
		"on_finish": func(jj: Dictionary, _pay: int) -> void: _done(jj),
		"on_cancel": func(jj: Dictionary) -> void: _done(jj),
	}
	if kind == "field":
		j["title"] = "Get a %s out of the mud off %s" % [car_name, street]
		j["needs"] = func(p: Node3D) -> String:
			var v: Variant = p.get("vehicle") if p != null else null
			return "" if v is Car and not (v as Car).drive_modes().is_empty() else "You need a four-by-four: Delayed & Lost lends one at the yard."
		j["stops"] = [
			{"name": "Find the %s" % car_name, "address": "Off %s" % street, "at": at, "radius": 28.0, "wait": 0.5, "in_vehicle": null,
				"hint": "It's in the mud off the road. Mind you don't join it",
				"done_line": "Strap or winch on (T), then pull it out onto the road"},
			{"name": "Pull it out onto the road", "address": street, "at": road_at, "radius": 45.0, "wait": 1.5,
				"hint": "Strap on (T), take up the slack and pull: a run at the strap snatches it out. 4L if you're in it too",
				"holding": "Unhook (T) and let them drive it home.",
				"check": func(_s: Dictionary, jj: Dictionary) -> bool: return out_of_it(jj)},
		]
	else:
		var back := dl.point(DelayedLost.RETURN_AT)
		j["title"] = "Winch a %s out of the rough off %s" % [car_name, street]
		j["needs"] = func(p: Node3D) -> String:
			var v: Variant = p.get("vehicle") if p != null else null
			return "" if v is Car and (v as Car).model_id == "rollback" else "You need a rollback: Delayed & Lost lends one at the yard."
		j["stops"] = [
			{"name": "Winch the %s up" % car_name, "address": "Off %s" % street, "at": road_at, "radius": 22.0, "wait": 1.5,
				"hint": "Back the deck toward it from the road, deck down (G), hook the winch (T), winch it up (Y), strap it (B), deck up (R)",
				"check": func(_s: Dictionary, jj: Dictionary) -> bool: return dl.car_loaded(jj)},
			{"name": "Bring it to the yard", "address": "Delayed & Lost yard", "at": back, "radius": 20.0, "wait": 1.5,
				"hint": "Park; the crew takes it off",
				"check": func(_s: Dictionary, jj: Dictionary) -> bool: return dl.car_loaded(jj),
				"on_reach": func(_s: Dictionary, jj: Dictionary) -> void:
					var c: Variant = jj["data"].get("car")
					if is_instance_valid(c) and c is Node3D:
						dl.remove_body(c as Node3D)},
		]
	return j


## Puts the car in the mud: at the spot at an angle off the street, dug
## in, dead, with its driver standing beside it.
func _prepare(j: Dictionary) -> String:
	var data: Dictionary = j["data"]
	var g: Vector2 = data["spot"]
	var along: Vector2 = data["along"]
	var dir := along.rotated(deg_to_rad(randf_range(-70.0, 70.0)) + (PI if randf() < 0.5 else 0.0))
	var car := Car.new()
	car.model_id = str(data["model"])
	var colours: Array = CarModels.get_model(car.model_id)["colours"]
	car.paint = Color.html(str(colours.pick_random()))
	car.owner_id = "recovery_job" # somebody else's
	car.name = "Recovery_%s" % car.model_id
	var main := dl.economy.main if dl.economy != null and dl.economy.main != null else dl
	main.add_child(car)
	var w := dl.economy.world if dl.economy != null else null
	var y := w.terrain.at(g, 0.4) if w != null else Vector3(g.x, 0.4, g.y)
	car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.y)), y)
	car.reset_physics_interpolation()
	if main.get("cars") is Array:
		(main.get("cars") as Array).append(car)
	car.stalled = true
	car.start_parked()
	# Dug in: as deep as it would have got spinning there.
	var sink := float(KINDS[str(data["kind"])]["sink"])
	for i in car._sink.size():
		car._sink[i] = sink
	car.crashed.connect(func(speed: float) -> void:
		if speed > 3.0:
			data["knocks"] = float(data.get("knocks", 0.0)) + (speed - 3.0) * 0.04)
	data["car"] = car
	# Its driver, out beside it, waiting.
	var who := MissionPerson.new()
	who.name = "RecoveryClient"
	var look: int = int(data["look"])
	who.setup(LOOKS[look], "recovery_client_%d" % look)
	main.add_child(who)
	var side := Vector2(-dir.y, dir.x) * 2.4
	var stand := g + side
	who.place(w.terrain.at(stand, 0.0) if w != null else Vector3(stand.x, 0.0, stand.y), car.global_position)
	data["person"] = who
	data["spawned"] = [car, who]
	(j["stops"] as Array)[0]["at"] = car.global_position
	return ""


## The stuck car's back on firm ground (the street, or gravel), on its
## wheels, with nothing hooked to it.
func out_of_it(j: Dictionary) -> bool:
	var c: Variant = j["data"].get("car")
	if not (is_instance_valid(c) and c is Car):
		return false
	var car := c as Car
	if car.global_basis.y.y < 0.8 or car.linear_velocity.length() > 1.0:
		return false
	for n in car.get_tree().get_nodes_in_group("vehicles"):
		var v := n as Car
		if v != null and v.tow_line != null and v.tow_line.other == car:
			return false
	var down := 0
	for i in car._n:
		if car._hits[i] == null:
			continue
		down += 1
		if not OUT_KINDS.has(car._kind[i]):
			return false
	return down >= 3


## Their line, out loud, when you first get near them (DelayedLost calls
## it as the job runs).
const GREET_RANGE := 30.0


func greet(j: Dictionary, who: Node3D) -> void:
	var data: Dictionary = j["data"]
	var p: Variant = data.get("person")
	if data.get("greeted", false) or not (is_instance_valid(p) and p is MissionPerson) or who == null:
		return
	if (p as Node3D).global_position.distance_to(who.global_position) < GREET_RANGE:
		data["greeted"] = true
		(p as MissionPerson).say(str(j.get("line", "")), 6.0)


## The job's over: once you're clear, they drive their car home (or it's
## on your deck and gone already), and the driver with it.
func _done(j: Dictionary) -> void:
	var p: Variant = j["data"].get("person")
	if is_instance_valid(p) and p is MissionPerson:
		(p as MissionPerson).say("Don't tell anybody.", 3.0)
