extends SceneTree
## Checks the street challenges (scripts/activities/, docs/design.md 8½):
##
##   godot --headless --path . --script res://tools/activities_check.gd
##
## Loads the town and says where every spot in data/activities.json
## landed (all must place, inside the play area), each run's and race's
## length and par and the town's board. Then drives: a car past a speed
## display (the display shows a number and a record's kept), a run from
## its start through each gate to its finish (it starts, ticks each gate,
## finishes, keeps a best and a ghost), the practice loop for two laps (it
## goes straight on into the next lap, the GPS showing the course past
## each checkpoint), and off the Queen Parkade's roof
## jump (it counts, and the car comes down on top of whatever it lands on,
## not through a roof). "ACTIVITIES" lines; exits 1 on any failure.
##
## --only=places  just the places, no driving.
## Your own records and ghosts are put back afterwards.

var _main: Node
var _world: WorldBuilder
var _fails := 0
var _args := OS.get_cmdline_user_args()


class Driver:
	var throttle := 0.0
	var brake := 0.0
	var steer := 0.0
	var handbrake := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("ACTIVITIES %s %s" % ["ok  " if ok else "FAIL", what])


func _run() -> void:
	TrafficManager.autostart = false
	PedestrianManager.autostart = false
	var gs: Node = root.get_node("GameState")
	var kept_records: Dictionary = (gs.get("records") as Dictionary).duplicate(true)
	gs.set("records", {})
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
		if acts != null and acts.runs != null:
			break
		await process_frame
	if acts == null:
		_check(false, "the Activities module is there")
		_finish(gs, kept_records)
		return
	var data := Activities.load_data()
	var wanted := 0
	for k: String in ["speed_traps", "jumps", "street_runs", "races", "mud_runs"]:
		wanted += (data.get(k, []) as Array).size()
	_check(acts.spots.size() == wanted, "every spot placed (%d of %d)" % [acts.spots.size(), wanted])
	for s in acts.spots:
		var at: Vector3 = s["at"]
		var inside := _world.is_in_play_area(Vector2(at.x, at.z))
		var info := "%-11s %-36s at (%.0f, %.0f, %.1f)" % [s["kind"], s.get("name", ""), at.x, at.z, at.y]
		if s.has("length"):
			info += "  %.0f m, %d gates, par %s" % [float(s["length"]), (s["gates"] as Array).size(), Activities.value_text(str(s["kind"]), float(s["par"]))]
		var b := Activities.board(s)
		info += "  board: " + ", ".join(b.map(func(r: Array) -> String: return "%s %s" % [r[0], Activities.value_text(str(s["kind"]), float(r[1]))]))
		_check(inside, info)
	if _args.has("--only=places"):
		_finish(gs, kept_records)
		return
	var player: Node3D = _main.get_node("Player")
	var car := Car.new()
	car.model_id = "civique"
	car.paint = Color(0.2, 0.4, 0.7)
	car.owner_id = "local"
	_main.add_child(car)
	(_main.get("cars") as Array).append(car)
	var d := Driver.new()
	car.ai_controls = d
	# --- a speed display ---
	var trap: Dictionary = {}
	for s in acts.spots:
		if s["kind"] == "speed_trap":
			trap = s
			break
	var tat: Vector3 = trap["at"]
	var tdir: Vector2 = trap["dir"]
	await _load_streets(Vector2(tat.x, tat.z), 160.0)
	var right := Vector2(-tdir.y, tdir.x)
	var start := Vector2(tat.x, tat.z) - tdir * 60.0 + right * 1.8
	_place(car, start, tdir)
	await physics_frame
	player.call("enter_vehicle", car)
	for i in 20:
		await physics_frame
	_place(car, start, tdir)
	car.linear_velocity = Vector3(tdir.x, 0, tdir.y) * 25.0
	d.throttle = 1.0
	for i in 240:
		await physics_frame
		if not Activities.record(str(trap["id"])).is_empty():
			break
	var rec := Activities.record(str(trap["id"]))
	_check(not rec.is_empty(), "speed display %s clocked the car: %s" % [trap["name"], rec])
	var shown := ""
	for l: Label3D in trap["display"]:
		shown = l.text
	_check(shown != "", "the display shows %s" % shown)
	d.throttle = 0.0
	d.brake = 1.0
	for i in 60:
		await physics_frame
	# --- a run, gate by gate (the car put at each in turn, moving) ---
	for kind: String in ["street_run", "race", "mud_run"]:
		var run: Dictionary = {}
		for s in acts.runs.runs:
			if s["kind"] == kind:
				run = s
				break
		var gates: Array = run["gates"]
		var g0: Vector2 = gates[0]["at"]
		var dir0: Vector2 = gates[0]["dir"]
		await _load_streets(g0, 120.0)
		d.brake = 0.0
		_place(car, g0 - dir0 * 22.0, dir0)
		car.linear_velocity = Vector3(dir0.x, 0, dir0.y) * 14.0
		d.throttle = 0.6
		for i in 120:
			await physics_frame
			if acts.runs.is_running():
				break
		_check(acts.runs.is_running(), "%s %s started through its start line" % [kind, run["name"]])
		for gi in range(1, gates.size()):
			var g: Vector2 = gates[gi]["at"]
			var dir: Vector2 = gates[gi]["dir"]
			await _load_streets(g, 80.0)
			# Wait a moment, so the times differ, then arrive at the gate.
			for i in 30:
				await physics_frame
			_place(car, g - dir * 6.0, dir)
			car.linear_velocity = Vector3(dir.x, 0, dir.y) * 12.0
			for i in 60:
				await physics_frame
				if not acts.runs.is_running() or acts.runs.next_gate() > gi:
					break
			_check(not acts.runs.is_running() or acts.runs.next_gate() > gi, "  gate %d of %d reached" % [gi, gates.size() - 1])
		var r := Activities.record(str(run["id"]))
		_check(not acts.runs.is_running() and not r.is_empty(), "%s finished: %s" % [kind, r])
		_check((r.get("splits", []) as Array).size() == gates.size() - 1, "  splits kept: %s" % [r.get("splits", [])])
		_check(FileAccess.file_exists(ActivityGhost.path_for(str(run["id"]))), "  ghost saved")
	# --- a practice loop: over the line it goes straight into the next lap ---
	var loop: Dictionary = {}
	for s in acts.runs.runs:
		if bool(s.get("laps", false)):
			loop = s
			break
	_check(not loop.is_empty(), "a practice loop placed")
	if not loop.is_empty():
		var lg: Array = loop["gates"]
		var l0: Vector2 = lg[0]["at"]
		var ld0: Vector2 = lg[0]["dir"]
		await _load_streets(l0, 120.0)
		d.brake = 0.0
		_place(car, l0 - ld0 * 22.0, ld0)
		car.linear_velocity = Vector3(ld0.x, 0, ld0.y) * 14.0
		d.throttle = 0.6
		for i in 120:
			await physics_frame
			if acts.runs.is_running():
				break
		_check(acts.runs.is_running() and acts.runs.lap() == 1, "practice loop %s started, lap 1" % loop["name"])
		for lap in [1, 2]:
			for gi in range(1, lg.size()):
				var g: Vector2 = lg[gi]["at"]
				var dir: Vector2 = lg[gi]["dir"]
				await _load_streets(g, 80.0)
				for i in 30:
					await physics_frame
				# The GPS shows the course on past the checkpoint, so you
				# know which way it turns before you get there.
				var gps := Gps.find(self)
				if lap == 1 and gps != null:
					_check(gps.active and gps.beyond.size() > 1, "  gate %d: the GPS shows the way on past it (%d points, next: %s)" % [gi, gps.beyond.size(), Gps.turn_text(gps.next_turn) if not gps.next_turn.is_empty() else "-"])
				_place(car, g - dir * 6.0, dir)
				car.linear_velocity = Vector3(dir.x, 0, dir.y) * 12.0
				for i in 60:
					await physics_frame
					if acts.runs.lap() > lap or acts.runs.next_gate() > gi:
						break
			_check(acts.runs.is_running() and acts.runs.lap() == lap + 1, "  lap %d done, straight on into lap %d (running: %s, lap %d)" % [lap, lap + 1, acts.runs.is_running(), acts.runs.lap()])
		var lr := Activities.record(str(loop["id"]))
		_check(not lr.is_empty() and FileAccess.file_exists(ActivityGhost.path_for(str(loop["id"]))), "  best lap kept with its ghost: %s" % [lr])
		_check(acts.runs._ghost.is_playing(), "  the best lap drives beside you")
		acts.runs.abandon("cancel")
		_check(not acts.runs.is_running(), "  stopping the loop stops it")
	# Going again shows the ghost.
	var again: Dictionary = acts.runs.runs[0]
	var ga: Vector2 = again["gates"][0]["at"]
	var gd: Vector2 = again["gates"][0]["dir"]
	await _load_streets(ga, 120.0)
	_place(car, ga - gd * 22.0, gd)
	car.linear_velocity = Vector3(gd.x, 0, gd.y) * 14.0
	for i in 120:
		await physics_frame
		if acts.runs.is_running():
			break
	_check(acts.runs.is_running() and acts.runs._ghost.is_playing(), "going again plays the ghost")
	player.call("exit_vehicle", _main)
	for i in 10:
		await physics_frame
	_check(not acts.runs.is_running(), "getting out stops the run")
	# --- every jump: clear to land, and a car off it counts ---
	player.call("enter_vehicle", car)
	for i in 10:
		await physics_frame
	for jump in acts.spots:
		if jump["kind"] != "jump":
			continue
		var lip: Vector3 = jump["at"]
		var jdir: Vector2 = jump["dir"]
		await _load_streets(Vector2(lip.x, lip.z), 160.0)
		var ramp_len := Parkade.JUMP_LENGTH if jump.get("node") == null else ActivityProps.RAMP_LENGTH
		var lip_h := Parkade.JUMP_LIP if jump.get("node") == null else ActivityProps.RAMP_LIP
		if jump.get("node") != null:
			var clear := _clear_ahead(car, lip, jdir, ramp_len)
			_check(clear == "", "%s: clear to land%s" % [jump["name"], "" if clear == "" else " (in the way: %s)" % clear])
		var run_up := Vector2(lip.x, lip.z) - jdir * (ramp_len + 16.0)
		var base_y := lip.y - lip_h
		if jump.get("node") != null:
			base_y = _world.terrain.at(run_up, 0.0).y
		car.global_transform = Transform3D(Basis.looking_at(Vector3(jdir.x, 0, jdir.y), Vector3.UP), Vector3(run_up.x, base_y + 0.6, run_up.y))
		car.linear_velocity = Vector3(jdir.x, 0, jdir.y) * 18.0
		car.angular_velocity = Vector3.ZERO
		car.reset_physics_interpolation()
		d.brake = 0.0
		d.throttle = 1.0
		for i in 600:
			await physics_frame
			if not Activities.record(str(jump["id"])).is_empty():
				break
		var jr := Activities.record(str(jump["id"]))
		_check(not jr.is_empty(), "off %s: %s" % [jump["name"], jr])
		if jump.get("node") == null:
			# Off the parkade the car comes down on the street or a roof
			# next door, never through a roof into the building under it.
			for i in 150:
				await physics_frame
			var at := car.global_position
			var hit := car.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(at + Vector3.UP * 40.0, at + Vector3.DOWN * 3.0, Layers.GROUND))
			var top := float((hit["position"] as Vector3).y) if not hit.is_empty() else at.y
			var on := str((hit["collider"] as Node).name) if not hit.is_empty() else "nothing"
			print("ACTIVITIES   landed at (%.0f, %.1f, %.0f) on %s" % [at.x, at.y, at.z, on])
			_check(at.y > top - 2.0, "off %s: not under a roof (car at %.1f m, ground over it at %.1f m)" % [jump["name"], at.y, top])
		d.throttle = 0.0
		d.brake = 1.0
		for i in 30:
			await physics_frame
	_finish(gs, kept_records)


## Anything solid on a ramp or the 40 m past its lip, 3.6 m wide (names, or "").
func _clear_ahead(car: Car, lip: Vector3, dir: Vector2, ramp_len: float) -> String:
	var space := car.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(3.6, 2.4, ramp_len + 40.0)
	var mid := Vector2(lip.x, lip.z) + dir * (40.0 - ramp_len) * 0.5
	var g := _world.terrain.at(mid, 1.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis.looking_at(Vector3(dir.x, 0, dir.y), Vector3.UP), g)
	q.collision_mask = Layers.SOLID
	q.exclude = [car.get_rid()]
	var names: Array[String] = []
	for hit: Dictionary in space.intersect_shape(q, 16):
		var n := hit["collider"] as Node
		if n != null and not str(n.get_path()).contains("Ramp_"):
			names.append(str(n.get_path()).get_file() if n.get_parent() == null else "%s/%s" % [n.get_parent().name, n.name])
	return ", ".join(names)


func _place(car: Car, at: Vector2, dir: Vector2) -> void:
	var p := _world.terrain.at(at, 0.6)
	car.global_transform = Transform3D(Basis.looking_at(Vector3(dir.x, 0, dir.y), Vector3.UP), p)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.reset_physics_interpolation()


func _load_streets(p: Vector2, radius: float) -> void:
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


func _finish(gs: Node, kept: Dictionary) -> void:
	gs.set("records", kept)
	gs.call("save_game")
	print("ACTIVITIES %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
