extends SceneTree
## Checks Delayed & Lost's freight docks and recoveries in the real town
## (DelayedLost dock_*, RecoveryJobs), headless:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/haul_check.gd [-- --only=docks,recovery]
##
##   docks     every freight site has its loading dock (data/edits.json
##             "prop=loading_dock"); its lane out front is clear of anything
##             solid; a hauler and loaded trailer lined up in the lane and
##             backed straight in stop against the bumpers and count as
##             docked, and the HUD's hint says what's left on the way
##   recovery  recovery spots turn up beside streets on soft ground; a car
##             put in one is dug in and won't drive out; a four-by-four
##             strapped to it in 4L pulls it out onto the street, and the
##             job's check says it's out (the listed spot nearest the yard;
##             --all tries every one, --spot=N one; --all --prune keeps only
##             the ones that work in data/recovery_spots.json: run it after
##             tools/make_recovery_spots.gd); a ramp recovery is set
##             up for the rollback (its winching is truck_test.gd's "rollback")
##
## One "HAUL" line per check; "HAUL FAIL" lines and a non-zero exit if any fail.

var _args := {}
var _fails := 0
var main: Node
var world: WorldBuilder
var dl: DelayedLost
var _driver := Node3D.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _ok(cond: bool, what: String) -> void:
	print("HAUL %s %s" % ["ok  " if cond else "FAIL", what])
	if not cond:
		_fails += 1


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	world = main.get_node("World")
	if not world.is_built:
		await world.built
	var menu := root.get_node_or_null("TitleMenu")
	if menu != null:
		await process_frame
		menu.call("_resume")
	dl = DelayedLost.find(self)
	root.add_child(_driver)
	var only: Array = str(_args.get("only", "docks,recovery")).split(",")
	if "docks" in only:
		for s: Dictionary in DelayedLost.SITES:
			await _dock(str(s["name"]))
	if "recovery" in only:
		await _recovery()
	print("HAUL %s" % ("all checks passed" if _fails == 0 else "%d FAILED" % _fails))
	quit(1 if _fails > 0 else 0)


func _go(at: Vector3) -> void:
	var player: Node3D = main.get_node("Player")
	player.global_position = at + Vector3.UP
	(main.get_node("CameraRig") as Node).call("snap_to_target")
	await world.streamer.prime(Vector2(at.x, at.z), 120.0)
	for i in 30:
		await physics_frame


func _spawn(id: String, xf: Transform3D) -> Car:
	var car := Car.new()
	car.model_id = id
	main.add_child(car)
	car.global_transform = xf
	car.reset_physics_interpolation()
	return car


# --- docks ------------------------------------------------------------------------------------

func _dock(site: String) -> void:
	var dock := dl.dock_xform(site)
	_ok(dock != Transform3D(), "%s has a loading dock" % site)
	if dock == Transform3D():
		return
	await _go(dock.origin)
	# The lane: nothing solid in a box a trailer wide out to the lines' end.
	var space := main.get_viewport().world_3d.direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.0, PlacedProps.DOCK_LINES - 3.0)
	q.shape = box
	q.collision_mask = Layers.SOLID
	var mid := dock * Vector3(0.0, 1.4, -PlacedProps.DOCK_FACE - 1.5 - box.size.z * 0.5)
	q.transform = Transform3D(dock.basis, mid)
	var hits := space.intersect_shape(q, 8)
	var names: Array[String] = []
	for h: Dictionary in hits:
		names.append(str((h["collider"] as Node).name))
	_ok(hits.is_empty(), "%s: the lane in front of the dock is clear%s" % [site, "" if hits.is_empty() else " (hits %s)" % ", ".join(names)])
	# A loaded rig lined up in the lane, backed straight in.
	var out := -dock.basis.z
	var tr_len := 14.63
	var tail_at := dock.origin + out * (PlacedProps.DOCK_FACE + 6.0)
	var tr_mid := tail_at + out * (tr_len * 0.5)
	var facing := Basis.looking_at(out, Vector3.UP)
	var trailer := _spawn("flatbed_trailer", Transform3D(facing, world.terrain.at(Vector2(tr_mid.x, tr_mid.z), 0.3)))
	var kp: Vector3 = trailer.global_transform * Vector3(0.0, 0.0, -6.4)
	var tractor := _spawn("hauler", Transform3D(facing, world.terrain.at(Vector2(kp.x, kp.z), 0.3) + out * float(CarModels.get_model("hauler")["shape"]["hitch"]["pos"][2])))
	for i in 60:
		await physics_frame
	Coupling.couple(tractor, trailer)
	for i in 2:
		for x: float in [-0.62, 0.62]:
			var c := Cargo.new()
			c.kind = "pallet_boxes"
			main.add_child(c)
			c.global_transform = Transform3D(trailer.global_basis, trailer.global_transform * Vector3(x, 1.55, -4.0 + i * 3.0))
	for i in 60:
		await physics_frame
	trailer.tie_downs.strap_all()
	var job := {"kind": "freight", "data": {"trailer": trailer, "site": site}}
	tractor.driver = _driver
	Input.action_press("brake_reverse", 0.35)
	var t := 0.0
	var hint_far := ""
	while t < 25.0 and not dl.is_docked(job):
		await physics_frame
		t += 1.0 / 60.0
		var d := dl.dock_state(job)
		if hint_far == "" and float(d["gap"]) > 2.0:
			hint_far = "gap %.1f m" % float(d["gap"])
		Input.action_press("brake_reverse", 0.35 if float(d["gap"]) > 1.5 else 0.15)
	Input.action_release("brake_reverse")
	for i in 60:
		await physics_frame
	var d := dl.dock_state(job)
	_ok(dl.is_docked(job), "%s: backed in from 6 m out in %.1f s, docked (tail %.2f m from the bumpers, %.2f m off the middle, %.1f° off square)" % [
		site, t, float(d["gap"]), float(d["side"]), float(d["angle"])])
	# The bumpers stop it: held in reverse, it doesn't go through.
	Input.action_press("brake_reverse", 0.6)
	for i in 120:
		await physics_frame
	Input.action_release("brake_reverse")
	d = dl.dock_state(job)
	_ok(float(d["gap"]) > -0.25, "%s: the dock stops the trailer (tail %.2f m from the bumpers after 2 s more reversing)" % [site, float(d["gap"])])
	Coupling.uncouple(tractor)
	for n in main.get_children():
		if n == tractor or n == trailer or (n is Cargo and (n as Cargo).global_position.distance_to(dock.origin) < 30.0):
			n.queue_free()
	await physics_frame


# --- recoveries -------------------------------------------------------------------------------

func _recovery() -> void:
	seed(int(_args.get("seed", "7")))
	var rec := dl.recovery
	var near := dl.yard.origin
	var spots: Array[Dictionary] = []
	var t0 := Time.get_ticks_msec()
	for i in 12:
		var s := rec.find_spot(Vector2(near.x, near.z), 150.0, 9000.0, "field")
		if not s.is_empty():
			spots.append(s)
	_ok(spots.size() >= 12, "picked 12 field recovery spots (%.1f ms each; %d in data/recovery_spots.json, %d ramp)" % [(Time.get_ticks_msec() - t0) / 12.0, RecoveryJobs.spots("field").size(), RecoveryJobs.spots("ramp").size()])
	# Each listed spot still has the ground it was picked for (the masks
	# change: make_recovery_spots.gd again if this fails).
	var stale := 0
	for kind: String in ["field", "ramp"]:
		for sp: Array in RecoveryJobs.spots(kind):
			if not (RecoveryJobs.GROUND[kind] as Array).has(rec._kind_at(world, Vector2(sp[0], sp[1]))):
				stale += 1
	_ok(stale == 0, "every listed spot is still on its ground (%d aren't: run tools/make_recovery_spots.gd)" % stale)
	var streets := {}
	for s in spots:
		streets[s["street"]] = true
	print("HAUL     on %s" % ", ".join(streets.keys()))
	if spots.is_empty():
		return
	# One job, run on the ground: the listed field spot nearest the yard
	# (the same one however the list grows), every one with --all, or one
	# by its index with --spot=N.
	var listed := RecoveryJobs.spots("field")
	var which: Array = []
	if _args.has("all"):
		which = range(listed.size())
	elif _args.has("spot"):
		which = [int(_args["spot"])]
	else:
		var best := 0
		for i in listed.size():
			if Vector2(near.x, near.z).distance_to(Vector2(listed[i][0], listed[i][1])) < Vector2(near.x, near.z).distance_to(Vector2(listed[best][0], listed[best][1])):
				best = i
		which = [best]
	var stuck_ones: Array[String] = []
	var good: Array = []
	for i: int in which:
		var sp: Array = listed[i]
		var spot := {"pos": Vector2(sp[0], sp[1]), "road": Vector2(sp[2], sp[3]), "along": Vector2(sp[4], sp[5]), "street": str(sp[6])}
		var before := _fails
		await _pull_out(spot)
		if _fails == before:
			good.append(sp)
		else:
			stuck_ones.append("%d (%s)" % [i, sp[6]])
	if which.size() > 1 and _args.has("prune"):
		# Keep only the spots that are a real job: dug in for good, and
		# pulled out to the street by a four-by-four on a strap.
		var f := FileAccess.open(RecoveryJobs.SPOTS_FILE, FileAccess.READ)
		var all: Dictionary = JSON.parse_string(f.get_as_text())
		f.close()
		all["field"] = good
		var out_list: Array = all.get("left_out", [])
		for sp: Array in listed:
			if not good.has(sp):
				out_list.append([sp[0], sp[1]])
		all["left_out"] = out_list
		f = FileAccess.open(RecoveryJobs.SPOTS_FILE, FileAccess.WRITE)
		f.store_string(JSON.stringify(all, "", false) + "\n")
		f.close()
		print("HAUL     pruned data/recovery_spots.json to the %d field spots that work (dropped %s)" % [good.size(), ", ".join(stuck_ones)])
		_fails = 0
	elif which.size() > 1:
		_ok(stuck_ones.is_empty(), "every listed field spot pulled out (%d tried%s)" % [which.size(), "" if stuck_ones.is_empty() else "; not: " + ", ".join(stuck_ones)])
	# The other kind: dug in just off the road, for the rollback.
	var rs := rec.find_spot(Vector2(near.x, near.z), 150.0, 9000.0, "ramp")
	_ok(not rs.is_empty(), "a ramp recovery spot turns up%s" % ("" if rs.is_empty() else " off %s" % rs["street"]))
	if not rs.is_empty():
		var rj := rec.job("ramp", rs)
		var rerr := str((rj["prepare"] as Callable).call(rj))
		var rc: Car = rj["data"].get("car")
		_ok(rerr == "" and rc != null and str(rj["truck"]) == "rollback" and not dl.car_loaded(rj),
			"a ramp recovery is set up for the rollback (the car %.1f m from the road)" % (Vector2(rc.global_position.x, rc.global_position.z).distance_to(rs["road"]) if rc != null else -1.0))
		if rc != null:
			dl.remove_body(rc)
		var rp: Variant = rj["data"].get("person")
		if is_instance_valid(rp):
			(rp as Node).queue_free()
	await physics_frame


## A field recovery at `spot`, run on the ground: the car put in the mud,
## a Rammer strapped on in 4L, out onto the street. True if it's out.
func _pull_out(spot: Dictionary) -> bool:
	var rec := dl.recovery
	var job := rec.job("field", spot)
	var err := str((job["prepare"] as Callable).call(job))
	_ok(err == "", "a field recovery is set up off %s%s" % [spot["street"], "" if err == "" else ": " + err])
	var car: Car = job["data"]["car"]
	await _go(car.global_position)
	for i in 120:
		await physics_frame
	var kinds := []
	for i in car._n:
		kinds.append(GroundMap.KINDS[car._kind[i]]["name"] if car._hits[i] != null else "-")
	_ok(not car.freeze and rec.SOFT.has(car._kind[0]), "the car's in the mud (%s), dug in %.2f m" % [", ".join(kinds), car._sink[0]])
	# It won't drive itself out.
	car.stalled = false
	car.driver = _driver
	var start := car.global_position
	Input.action_press("accelerate", 1.0)
	for i in 240:
		await physics_frame
	Input.action_release("accelerate")
	car.driver = null
	car.stalled = true
	# (In a job it's dead anyway: this says the mud holds it.)
	_ok(car.global_position.distance_to(start) < 5.0, "floored for 4 s it only moves %.1f m: stuck" % car.global_position.distance_to(start))
	_ok(not rec.out_of_it(job), "the job doesn't count it out yet")
	# A four-by-four on the way out, strapped on, pulls it in 4L.
	var road: Vector2 = spot["road"]
	var g := Vector2(car.global_position.x, car.global_position.z)
	var way := (road - g).normalized()
	var puller_at := g + way * (float(car.shape["length"]) * 0.5 + 3.5)
	var face := Basis.looking_at(Vector3(way.x, 0.0, way.y), Vector3.UP)
	var puller := _spawn("rammer", Transform3D(face, world.terrain.at(puller_at, 0.4)))
	puller.global_position += Vector3(way.x, 0.0, way.y) * 2.6
	for i in 60:
		await physics_frame
	puller.driver = _driver
	puller.set_drive_mode("4L")
	var msg := puller.line_action()
	_ok(puller.tow_line != null, "strapped on: \"%s\"" % msg)
	var t := 0.0
	var on_road := false
	while t < 60.0 and not rec.out_of_it(job):
		await physics_frame
		t += 1.0 / 60.0
		# Drive toward the street, and on along it once there.
		var here := Vector2(puller.global_position.x, puller.global_position.z)
		# Up onto the street, then along it, as a driver would.
		var along: Vector2 = spot["along"]
		if here.distance_to(road) < 4.0:
			on_road = true
		var target := road + along * 30.0 if on_road else road
		var f := -puller.global_basis.z
		var to := (target - here)
		var turn := Vector2(f.x, f.z).angle_to(to)
		Input.action_press("steer_left" if turn < 0.0 else "steer_right", clampf(absf(turn) * 2.0, 0.0, 1.0))
		Input.action_release("steer_right" if turn < 0.0 else "steer_left")
		# The car's out on the pavement: stop, and take the strap off.
		var out := car._kind[0] == GroundMap.PAVED and car._kind[2] == GroundMap.PAVED
		# No faster than a driver pulling a car out would (18 km/h): up a
		# gentle bank it comes out in a few seconds, and flat out the
		# pickup was across the street dragging it into the grass beyond.
		Input.action_press("accelerate", 0.7 if to.length() > 3.0 and not out and puller.speed < 5.0 else 0.0)
		if out:
			Input.action_press("brake_reverse", 0.6)
			if puller.tow_line != null and absf(puller.speed) < 0.3:
				puller.line_action()
		if _args.has("verbose") and int(t * 60.0) % 120 == 0:
			print("  t=%.0f puller %.1f km/h %s to go %.1f m, tension %.0f kN, car moved %.1f m, car on %s, puller on %s" % [t, puller.speed * 3.6, puller.drive_mode, to.length(),
				puller.tow_line.tension / 1000.0 if puller.tow_line != null else -1.0, car.global_position.distance_to(start), GroundMap.KINDS[car._kind[0]]["name"], GroundMap.KINDS[puller._kind[0]]["name"]])
		if to.length() <= 3.0:
			Input.action_press("brake_reverse", 0.5)
			if puller.tow_line != null and absf(puller.speed) < 0.2 and car.linear_velocity.length() < 0.3:
				puller.line_action()
	for a in ["accelerate", "brake_reverse", "steer_left", "steer_right"]:
		Input.action_release(a)
	for i in 120:
		await physics_frame
		if puller.tow_line != null and absf(puller.speed) < 0.2:
			puller.line_action()
	var ok := rec.out_of_it(job)
	_ok(ok, "pulled out onto %s in %.1f s (most knocks %.2f)" % [spot["street"], t, float(job["data"].get("knocks", 0.0))])
	dl.remove_body(car)
	puller.queue_free()
	var p: Variant = job["data"].get("person")
	if is_instance_valid(p):
		(p as Node).queue_free()
	await physics_frame
	return ok
