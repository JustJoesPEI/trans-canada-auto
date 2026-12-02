class_name RecoveryJobs
extends RefCounted
## Delayed & Lost's recoveries: somebody's car stuck off the road, and you
## sent to get it out (docs/design.md: "towing someone out of a field").
## Offered at the dispatch window once you've done a couple of tows
## (DelayedLost.LICENCES "recovery"); the yard lends what each needs.
##
##   field   bogged in a field, a bog or the sand, 8 to 60 m off the
##           street: the yard lends a four-by-four (KINDS "field" truck)
##           and you strap it out (or winch it, the Rammer has one), back
##           onto the pavement. Drive in too far and you're the next job.
##   ramp    went off a ramp or the edge of the road and dug in 4 to 10 m
##           out: the rollback winches it up its deck from the road and
##           brings it in, as a tow does, only harder to reach.
##
## Where: a spot beside a street from data/recovery_spots.json (spots()),
## worked out from the ground maps the town is built with, so a field job's
## car really sits in mud (GroundMap FIELD, WET, SAND). The car is put there dug in (Car._sink)
## and won't start; its driver waits beside it with a line over their head
## and gets out of the way once you're there. Pay: by the distance, the
## time and the knocks the car takes on its way out (DelayedLost's tow
## condition).

const SOFT := [GroundMap.FIELD, GroundMap.WET, GroundMap.SAND]
## How firm ground has to be to count as out (GroundMap "soft" up to this:
## pavement, gravel; not lawn, where a car this dug in would sink again).
const OUT_KINDS := [GroundMap.PAVED, GroundMap.GRAVEL]
const KINDS := {
	"field": {"truck": "rammer", "off": [8.0, 60.0], "sink": 0.17},
	"ramp": {"truck": "rollback", "off": [4.0, 10.0], "sink": 0.12},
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
		var spot := find_spot(Vector2(near.x, near.z), 300.0, 2600.0, kind)
		if spot.is_empty():
			# Mud's scarce near some parts of town: anywhere in it, then.
			spot = find_spot(Vector2(near.x, near.z), 150.0, 9000.0, kind)
		if spot.is_empty():
			continue
		out.append(job(kind, spot))
	return out


## Where cars can be stuck: every spot beside a street with the right
## ground under a car's footprint, worked out once from the ground maps and
## the streets (tools/make_recovery_spots.gd writes SPOTS_FILE; run it again
## after the ground masks or the streets change). {"field": [...], "ramp":
## [...]}, each spot [x, z, road x, road z, along x, along z, street].
const SPOTS_FILE := "res://data/recovery_spots.json"
static var _spots := {}


static func spots(kind: String) -> Array:
	if _spots.is_empty():
		var f := FileAccess.open(SPOTS_FILE, FileAccess.READ)
		var j: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_spots = j if j is Dictionary else {"field": [], "ramp": []}
	return _spots.get(kind, [])


## A spot of `kind` `min_m` to `max_m` from `near`: {"pos": Vector2, "road":
## the street's edge nearest it, "along": the street's way there, "street":
## its name}, or {} if there's none.
func find_spot(near: Vector2, min_m: float, max_m: float, kind: String) -> Dictionary:
	var fits: Array = []
	for sp: Array in spots(kind):
		var d := near.distance_to(Vector2(sp[0], sp[1]))
		if d >= min_m and d <= max_m:
			fits.append(sp)
	if fits.is_empty():
		return {}
	var sp: Array = fits.pick_random()
	return {"pos": Vector2(sp[0], sp[1]), "road": Vector2(sp[2], sp[3]), "along": Vector2(sp[4], sp[5]), "street": str(sp[6])}


## The ground under a stuck car, by kind: real mud for a field job (it has
## to hold the car), any open ground off a ramp (it's dug in and dead; the
## rollback's winch does the work).
const GROUND := {"field": SOFT, "ramp": [GroundMap.FIELD, GroundMap.WET, GroundMap.SAND, GroundMap.ROUGH, GroundMap.LAWN]}
## One spot a side every this many metres of street, at most (mud beside
## a street is scarce, rough grass isn't).
const SCAN_STEP := {"field": 15.0, "ramp": 60.0}


## Every spot of `kind` in town (for tools/make_recovery_spots.gd): each
## named street, both sides, every SCAN_STEP m, the first offset out that
## has the ground right round a car's footprint.
func scan(kind: String) -> Array:
	var w := dl.economy.world if dl.economy != null else null
	var out: Array = []
	if w == null or w.network == null:
		return out
	var off: Array = KINDS[kind]["off"]
	for e: RoadNetwork.RoadEdge in w.network.edges:
		if e.minor or e.bridge or e.roundabout or e.is_highway() or e.name == "" or e.points.size() < 2:
			continue
		var step := float(SCAN_STEP[kind])
		var run := step * 0.5
		for k in e.points.size() - 1:
			var a := e.points[k]
			var b := e.points[k + 1]
			var seg := a.distance_to(b)
			var along := (b - a) / maxf(seg, 0.001)
			while run < seg:
				var p := a + along * run
				run += step
				for side: float in [1.0, -1.0]:
					var o := Vector2(-along.y, along.x) * side
					var edge := e.half_width + e.walk(1 if side > 0.0 else -1) + e.shoulder
					var d := float(off[0])
					while d <= float(off[1]):
						var q := p + o * (edge + d)
						var r := p + o * maxf(0.0, e.half_width - 1.6)
						if _ground_round(w, q, along, GROUND[kind]) and w.is_in_play_area(q) and not _on_mud_run(w, q) and not _blocked(w, q, r):
							out.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1), snappedf(r.x, 0.1), snappedf(r.y, 0.1),
								snappedf(along.x, 0.001), snappedf(along.y, 0.001), e.name])
							break
						d += 3.0
			run -= seg
	return out


var _chunk_cache := {} ## chunk key -> StreetData.Chunk (scan only)


## Something solid between a stuck car at `q` and the street at `r`, a car's
## width either side of the way out: a fence, wall or hedge from the map
## editor, a fenced area (map_config.json "fences") or a building. A car
## behind one can't be pulled to the street, so it's no spot for a job.
func _blocked(w: Node, q: Vector2, r: Vector2) -> bool:
	var way := (r - q).normalized()
	var side := Vector2(-way.y, way.x) * 1.0
	var paths := [[q, r], [q + side, r + side], [q - side, r - side]]
	var walls: Array[PackedVector2Array] = []
	for l: Dictionary in w.data.lines:
		walls.append(l["pts"])
	var fenced: Dictionary = w.data.config.get("fences", {})
	var size: float = w.data.chunk_size
	var keys := {}
	for t in 9:
		var at := q.lerp(r, t / 8.0)
		keys[Vector2i(floori(at.x / size), floori(at.y / size))] = true
	for k: Vector2i in keys:
		if not _chunk_cache.has(k):
			_chunk_cache[k] = w.data.load_chunk(k.x, k.y) if w.data.has_chunk(k.x, k.y) else null
		var ch: StreetData.Chunk = _chunk_cache[k]
		if ch == null:
			continue
		for a in ch.areas:
			if fenced.has(str(a.tags.get("name", ""))):
				var ring := a.ring.duplicate()
				ring.append(ring[0])
				walls.append(ring)
		for b in ch.buildings:
			var ring := b.ring.duplicate()
			ring.append(ring[0])
			walls.append(ring)
	for wall in walls:
		for i in wall.size() - 1:
			for pth: Array in paths:
				if Geometry2D.segment_intersects_segment(pth[0], pth[1], wall[i], wall[i + 1]) != null:
					return true
	return false


## Clear of a mud run's course (data/activities.json "mud_runs"): its mud
## is soft ground by a street like any, but a stranger's car dug into a
## timed hole would block the trail.
const MUD_RUN_CLEAR := 25.0
var _courses: Array[PackedVector2Array] = []
var _courses_ready := false


func _on_mud_run(w: Node, q: Vector2) -> bool:
	if not _courses_ready:
		_courses_ready = true
		for r: Dictionary in Activities.load_data().get("mud_runs", []):
			var line := PackedVector2Array()
			var specs: Array = [r.get("start", {})]
			specs.append_array(r.get("checkpoints", []))
			specs.append(r.get("finish", {}))
			for g: Variant in specs:
				if not (g is Dictionary) or not (g as Dictionary).has("pos"):
					continue
				for ll: Variant in (g as Dictionary).get("via", []):
					var v: Vector3 = w.call("edit_xform", {"pos": ll}, 0.0).origin
					line.append(Vector2(v.x, v.z))
				var at: Vector3 = w.call("edit_xform", g, 0.0).origin
				line.append(Vector2(at.x, at.z))
			_courses.append(line)
	for line in _courses:
		for i in line.size() - 1:
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, line[i], line[i + 1])) < MUD_RUN_CLEAR:
				return true
	return false


## `kinds` of ground right round a car's footprint at `q`.
func _ground_round(w: Node, q: Vector2, along: Vector2, kinds: Array) -> bool:
	var across := Vector2(-along.y, along.x)
	for o: Vector2 in [Vector2.ZERO, along * 2.0, -along * 2.0, across * 1.2, -across * 1.2]:
		if not kinds.has(_kind_at(w, q + o)):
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
