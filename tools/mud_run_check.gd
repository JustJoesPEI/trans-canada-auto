extends SceneTree
## Drives a mud run's course (data/activities.json "mud_runs") in the real
## town, one vehicle after another, with the player in the seat so the run
## starts, times and scores as it does for a player, and says how each got
## on: the time, each gate, where it bogged down and whether it got out.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/mud_run_check.gd -- [--run=mud_plot7] [--car=halfton,halfton@4L,rammer@4L,civique]
##
## The driver steers for a point a few metres along the trail, holds a
## crawl in the mud and on the climb and a little more on the track, and
## when it stops moving it rocks (back a metre or two, then at it again),
## as a player would before reaching for the winch. A vehicle that hasn't
## moved 10 m in STUCK_FOR s is stuck for good: that's where the winch or
## a tow comes in, and it's said where.
##
## One "MUDRUN" line per vehicle and gate. A four-by-four in 4L should get
## round; a car or a pickup in 2H should find somewhere it can't.

const LOOK := 7.0 ## how far along the trail it steers for (m)
const STUCK_FOR := 45.0 ## seconds without 10 m of progress: stuck for good
const LIMIT := 900.0 ## give up on a vehicle after this long (s)

var _main: Node
var _world: WorldBuilder


class Driver:
	var throttle := 0.0
	var brake := 0.0
	var steer := 0.0
	var handbrake := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	var gs: Node = root.get_node("GameState")
	var kept: Dictionary = (gs.get("records") as Dictionary).duplicate(true)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	_world = _main.get_node("World")
	if not _world.is_built:
		await _world.built
	var acts: Activities = null
	for i in 900:
		acts = Activities.find(self)
		if acts != null and not acts.spots.is_empty():
			break
		await process_frame
	var run: Dictionary = {}
	var want := str(args.get("run", "mud_plot7"))
	for s in acts.runs.runs:
		if str(s["id"]) == want:
			run = s
	if run.is_empty():
		print("MUDRUN FAIL no mud run %s" % want)
		quit(1)
		return
	# The whole trail, start to finish.
	var gates: Array = run["gates"]
	var line := PackedVector2Array([gates[0]["at"]])
	var gate_at: Array[float] = [0.0]
	for i in range(1, gates.size()):
		var way: PackedVector2Array = gates[i]["way"]
		for k in range(1, way.size()):
			line.append(way[k])
		gate_at.append(RoadNetwork.polyline_length(line))
	var total := RoadNetwork.polyline_length(line)
	print("MUDRUN %s: %.0f m, %d gates, par %s" % [run["name"], total, gates.size(), Activities.value_text("mud_run", float(run["par"]))])
	var player: Node3D = _main.get_node("Player")
	var cars := str(args.get("car", "halfton,halfton@4L,rammer@4L,civique")).split(",")
	var fails := 0
	for id: String in cars:
		gs.set("records", {})
		var ok := await _drive(id, acts, run, line, gate_at, total, player)
		if not ok and id.contains("@4L"):
			fails += 1 # a truck in 4L should get round
	gs.set("records", kept)
	gs.call("save_game")
	print("MUDRUN %s" % ("FAIL (%d)" % fails if fails > 0 else "OK"))
	quit(1 if fails > 0 else 0)


func _drive(id: String, acts: Activities, run: Dictionary, line: PackedVector2Array, gate_at: Array[float],
		total: float, player: Node3D) -> bool:
	var g0: Vector2 = line[0]
	var dir0: Vector2 = (run["gates"][0]["dir"] as Vector2)
	await _load_round(g0, 160.0)
	var car := Car.new()
	car.model_id = id.get_slice("@", 0)
	car.paint = Color(0.5, 0.15, 0.12)
	car.owner_id = "local"
	_main.add_child(car)
	(_main.get("cars") as Array).append(car)
	if id.contains("@"):
		car.set_drive_mode(id.get_slice("@", 1))
	var back := g0 - dir0 * 18.0
	car.global_transform = Transform3D(Basis.looking_at(Vector3(dir0.x, 0, dir0.y), Vector3.UP), _world.terrain.at(back, 0.8))
	car.reset_physics_interpolation()
	player.call("enter_vehicle", car)
	var d := Driver.new()
	car.ai_controls = d
	for i in 60:
		await physics_frame
	var t := 0.0
	var started := false
	var best_d := 0.0 ## furthest along the trail (m)
	var since := 0.0 ## seconds since the last 10 m of progress
	var mark := 0.0
	var rocking := 0.0
	var stuck_at := ""
	var deepest := 0.0
	var reported := 1
	var streamed := g0
	while t < LIMIT:
		await physics_frame
		t += 1.0 / 60.0
		var p3 := car.global_position
		var p := Vector2(p3.x, p3.z)
		if p.distance_to(streamed) > 60.0:
			streamed = p
			_world.streamer._focus = p
			_world.streamer._has_focus = true
		started = started or acts.runs.is_running()
		var s := _along(line, p)
		best_d = maxf(best_d, s)
		if best_d > mark + 10.0:
			mark = best_d
			since = 0.0
		else:
			since += 1.0 / 60.0
		for k: float in car._sink:
			deepest = maxf(deepest, k)
		while reported < gate_at.size() and best_d >= gate_at[reported] - 6.0:
			print("MUDRUN   %-12s gate %d of %d at %5.1f s" % [id, reported, gate_at.size() - 1, t])
			reported += 1
		if started and not acts.runs.is_running() and best_d > total - 15.0:
			break
		if since > STUCK_FOR:
			stuck_at = "%.0f m along (%s), dug in %.2f m" % [best_d, _what(p), deepest]
			break
		# Steer for a point LOOK m on along the trail.
		var aim: Vector2 = RoadNetwork.sample(line, minf(s + LOOK, total))[0]
		var fwd := -car.global_transform.basis.z
		var f := Vector2(fwd.x, fwd.z).normalized()
		var to := (aim - p).normalized()
		var cross := f.x * to.y - f.y * to.x
		d.steer = clampf(-cross * 2.5, -1.0, 1.0)
		# Speed: a crawl in the mud and on the clay, a bit more on the track.
		var kind := GroundMap.KINDS[car.ground] if car.ground >= 0 and car.ground < GroundMap.KINDS.size() else {}
		var soft := float(kind.get("soft", 0.0)) if not kind.is_empty() else 0.0
		var want := 5.0 if soft > 0.6 else 8.0
		if rocking > 0.0:
			# Back off a car length, then at it again.
			rocking -= 1.0 / 60.0
			d.throttle = 0.0
			d.brake = 1.0
			d.steer = -d.steer
		elif since > 6.0 and absf(car.speed) < 0.5 and fmod(since, 8.0) < 1.0 / 60.0 * 2.0:
			rocking = 1.6
		else:
			d.brake = 0.0
			d.throttle = clampf(0.35 + (want - car.speed) * 0.25, 0.15, 1.0)
	var ok := stuck_at == "" and t < LIMIT
	var r := Activities.record(str(run["id"]))
	if ok:
		print("MUDRUN %-14s round in %5.1f s (par %.0f): the run %s, best %s; dug in %.2f m at most" % [id, t, float(run["par"]),
			"timed it" if not r.is_empty() else "DIDN'T time it", Activities.value_text("mud_run", float(r.get("best", 0.0))) if not r.is_empty() else "-", deepest])
	else:
		print("MUDRUN %-14s STUCK after %.0f s: %s" % [id, t, stuck_at if stuck_at != "" else "out of time"])
	if acts.runs.is_running():
		acts.runs.abandon("cancel")
	player.call("exit_vehicle", _main)
	(_main.get("cars") as Array).erase(car)
	car.queue_free()
	for i in 10:
		await physics_frame
	return ok


## How far along the trail (m) the nearest point to p is.
static func _along(line: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	var at := 0.0
	var run := 0.0
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var dd := p.distance_to(q)
		if dd < best:
			best = dd
			at = run + a.distance_to(q)
		run += a.distance_to(b)
	return at


func _what(p: Vector2) -> String:
	var g := GroundMap.load_chunk(_world.data.city_dir, StreetData.chunk_key(floori(p.x / _world.data.chunk_size), floori(p.y / _world.data.chunk_size)),
		Rect2(Vector2(floori(p.x / _world.data.chunk_size), floori(p.y / _world.data.chunk_size)) * _world.data.chunk_size, Vector2.ONE * _world.data.chunk_size))
	return str(GroundMap.KINDS[g.kind_at(p.x, p.y)]["name"]) if g != null else "?"


func _load_round(p: Vector2, radius: float) -> void:
	var s := _world.streamer
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		s._focus = p
		s._has_focus = true
		s._update()
		s._reap()
		s._attach_finished(4)
		var ready := true
		for c in s._cells_within(p, radius):
			if s._dist(c, p) <= radius and not s._near.has(c):
				ready = false
				break
		if ready:
			break
		OS.delay_msec(3)
	await _world.wait_until_settled()
