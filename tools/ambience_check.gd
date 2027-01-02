extends SceneTree
## Checks the town's sounds (WorldAmbience, Footsteps), headless and
## without the town:
##
##   godot --headless --path . --script res://tools/ambience_check.gd
##
## Every clip they play is there and loads, the beds loop; the ambience map
## lines up with the ground (where the lidar has the harbour, the map has
## water; up on dry land, it hasn't); each kind of place brings up its own
## bed (the waterfront the harbour, the greenest park the leaves, the most
## built-up block the town's hum, a field the crickets); the crossings
## take turns, cuckoo and chirp, with the locator tock between; the hour
## rings as many strokes as it should from the nearest churches; and each
## kind of ground a foot finds has its step. One "AMBIENCE" line per
## check; exits non-zero with "AMBIENCE FAIL" lines if any fail.
##
## With `-- --town` it also loads the real town (a couple of minutes in the
## cloud) and walks the player off from the start with the real controls:
## the feet sound on what they land on, the beds play, birds come to sing
## in the trees, and sent to the waterfront the harbour's the loudest.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if ok:
		print("AMBIENCE ok   %s" % what)
	else:
		_failures += 1
		print("AMBIENCE FAIL %s" % what)


func _run() -> void:
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	var amb := WorldAmbience.new()
	amb.quiet = true
	root.add_child(amb)
	_check_clips(amb)
	_check_map(amb)
	_check_beds(amb)
	_check_crossings()
	_check_bells(amb)
	_check_steps()
	amb.queue_free()
	if OS.get_cmdline_user_args().has("--town"):
		await _check_town()
	print("AMBIENCE %s" % ("all checks passed" if _failures == 0 else "%d FAILED" % _failures))
	quit(1 if _failures > 0 else 0)


func _check_clips(amb: WorldAmbience) -> void:
	var missing: Array[String] = []
	var names: Array[String] = []
	for bed: String in WorldAmbience.BED_DB:
		names.append("bed_" + bed)
	for b: Array in WorldAmbience.SONGBIRDS:
		for v in int(b[1]):
			names.append("%s_%d" % [b[0], v])
	for c: Dictionary in WorldAmbience.CALLS:
		for v in int(c["n"]):
			names.append("%s_%d" % [c["name"], v])
	for n in ["bell_big", "bell_small", "crossing_cuckoo", "crossing_chirp", "crossing_tock"]:
		names.append(n)
	for g: String in Footsteps.GROUND_DB:
		for v in Footsteps.VARIANTS:
			names.append("step_%s_%d" % [g, v])
	for n in names:
		var path := WorldAmbience.DIR + n + ".ogg"
		if not ResourceLoader.exists(path) or load(path) == null:
			missing.append(n)
	_check(missing.is_empty(), "all %d clips load%s" % [names.size(), "" if missing.is_empty() else " (missing: %s)" % ", ".join(missing)])
	var looped := 0
	for bed: String in amb._beds:
		var s := (amb._beds[bed] as AudioStreamPlayer).stream as AudioStreamOggVorbis
		if s != null and s.loop:
			looped += 1
	_check(looped == WorldAmbience.BED_DB.size(), "the %d beds loop (%d do)" % [WorldAmbience.BED_DB.size(), looped])
	var long := true
	for bed: String in amb._beds:
		var s: AudioStream = (amb._beds[bed] as AudioStreamPlayer).stream
		long = long and s != null and s.get_length() >= 20.0
	_check(long, "every bed is at least 20 s (a shorter loop is heard going round)")


func _check_map(amb: WorldAmbience) -> void:
	_check(not amb._map.is_empty(), "the ambience map loads (%d x %d cells)" % [amb._w, amb._h])
	if amb._map.is_empty():
		return
	var terrain := Terrain.load_from("res://data/elevation.json", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var wet_sum := 0.0
	var wet_n := 0
	var dry_sum := 0.0
	var dry_n := 0
	var x0 := terrain.origin.x
	var z0 := terrain.origin.y
	var w := (terrain.nx - 1) * terrain.spacing
	var d := (terrain.nz - 1) * terrain.spacing
	for i in 20000:
		var x := x0 + rng.randf() * w
		var z := z0 + rng.randf() * d
		var h := terrain.height_at(x, z)
		if h < -0.5 and wet_n < 400: # (the lidar has the water at -1 m)
			# Out in the water: make sure it's the middle of it, not a hole by the shore.
			var all_wet := true
			for k in 8:
				var o := Vector2.from_angle(TAU * k / 8.0) * 60.0
				all_wet = all_wet and terrain.height_at(x + o.x, z + o.y) < Terrain.WATER_Y
			if all_wet:
				wet_sum += amb.sample(x, z).x
				wet_n += 1
		elif h > 8.0 and dry_n < 400:
			var all_dry := true
			for k in 8:
				var o := Vector2.from_angle(TAU * k / 8.0) * 250.0
				all_dry = all_dry and terrain.height_at(x + o.x, z + o.y) > Terrain.WATER_Y
			if all_dry:
				dry_sum += amb.sample(x, z).x
				dry_n += 1
	var wet := wet_sum / maxf(wet_n, 1)
	var dry := dry_sum / maxf(dry_n, 1)
	_check(wet_n > 50 and wet > 0.85, "out on the water the map is water (%.2f over %d spots)" % [wet, wet_n])
	_check(dry_n > 50 and dry < 0.05, "a long way from water it isn't (%.2f over %d spots)" % [dry, dry_n])


func _check_beds(amb: WorldAmbience) -> void:
	# The most of each layer on the map, and the bed it should bring up.
	var best := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var best_v := [-1.0, -1.0, -1.0]
	var field := Vector3.ZERO
	var field_v := -1.0
	for iz in range(0, amb._h, 3):
		for ix in range(0, amb._w, 3):
			var x := amb._origin.x + (ix + 0.5) * amb._cell
			var z := amb._origin.y + (iz + 0.5) * amb._cell
			var a := amb.around_at(Vector3(x, 0.0, z))
			# Water with land in reach (the waterfront); green and built as
			# they are (the park, downtown).
			var score := [a.x * (1.0 - a.x) * 4.0 if a.x < 0.9 else 0.0, a.y - a.w - a.z, a.w - a.y - a.z]
			for k in 3:
				if score[k] > best_v[k]:
					best_v[k] = score[k]
					best[k] = Vector3(x, 0.0, z)
			var f := a.z * (1.0 - a.y) * (1.0 - a.w) * (1.0 - a.x)
			if f > field_v:
				field_v = f
				field = Vector3(x, 0.0, z)
	var spots := {"the waterfront": [best[0], "harbour"], "the greenest park": [best[1], "leaves"],
		"the most built-up block": [best[2], "town"], "a field": [field, "field"]}
	for where: String in spots:
		var p: Vector3 = spots[where][0]
		var bed: String = spots[where][1]
		var lv := WorldAmbience.bed_levels(amb.around_at(p), 15.0)
		var loudest := ""
		var most := -INF
		for b: String in lv:
			# As heard: the level times the bed's own loudest.
			var db := float(WorldAmbience.BED_DB[b]) + linear_to_db(maxf(float(lv[b]), 0.001))
			if b != "breeze" and db > most:
				most = db
				loudest = b
		_check(loudest == bed, "at %s (%.0f, %.0f) the loudest bed is the %s (%s)" % [where, p.x, p.z, bed, loudest])
	# And the beds between places: nothing jumps, walking a straight line
	# (the beds follow over BED_FOLLOW on top of this).
	var jump := 0.0
	var a0 := amb.around_at(best[2])
	var steps := int(best[2].distance_to(best[0]) / 10.0)
	for i in range(1, steps):
		var p: Vector3 = best[2].lerp(best[0], float(i) / steps)
		var a1 := amb.around_at(p)
		jump = maxf(jump, (a1 - a0).length())
		a0 = a1
	# (The shore turns over about a hundred metres, some 0.12 in 10 m; a
	# jump from one cell of the map to the next would be 0.5 or more.)
	_check(jump < 0.2, "from downtown to the water, no 10 m changes the town sharply (biggest %.3f)" % jump)


func _check_crossings() -> void:
	var seen := {}
	var changes := 0
	var last := -2
	var was: float = TrafficSignal.clock
	for i in 400:
		TrafficSignal.clock = i * 0.25
		var w := WorldAmbience.crossing_walk("check")
		seen[w] = true
		if w != last:
			changes += 1
			last = w
	TrafficSignal.clock = was
	_check(seen.has(0) and seen.has(1) and seen.has(-1), "a crossing chirps, cuckoos and tocks in its turn")
	# 100 s is 2.6 cycles: each walk comes round, then the tock, about 10 times.
	_check(changes >= 8 and changes <= 12, "and changes as the lights do (%d changes in 100 s)" % changes)
	var green_ok := true
	for i in 400:
		TrafficSignal.clock = i * 0.25
		var w := WorldAmbience.crossing_walk("check")
		if w >= 0:
			green_ok = green_ok and TrafficSignal.lamp_at("check", w) == 2
	TrafficSignal.clock = was
	_check(green_ok, "the walk's only on while its way has the green")


func _check_bells(amb: WorldAmbience) -> void:
	_check(amb._churches.size() >= 5, "the map has its churches (%d)" % amb._churches.size())
	if amb._churches.is_empty():
		return
	var c: Dictionary = amb._churches[0]
	for ch: Dictionary in amb._churches:
		# The one nearest the middle of town, where several are in reach.
		if Vector2(float(ch["x"]), float(ch["z"])).length() < Vector2(float(c["x"]), float(c["z"])).length():
			c = ch
	amb._tolls.clear()
	amb.ring_hour(Vector3(float(c["x"]), 0.0, float(c["z"])), 15)
	var by := {}
	for t: Dictionary in amb._tolls:
		by[t["church"]] = int(by.get(t["church"], 0)) + 1
	var ok := not by.is_empty()
	for k in by:
		ok = ok and by[k] == 3
	_check(ok, "three o'clock rings three strokes from each of %d churches" % by.size())
	amb._tolls.clear()
	amb.ring_hour(Vector3(float(c["x"]), 0.0, float(c["z"])), 12)
	_check(amb._tolls.size() % 12 == 0 and amb._tolls.size() > 0, "noon rings twelve")
	amb._tolls.clear()
	amb.ring_hour(Vector3(1.0e6, 0.0, 1.0e6), 12)
	_check(amb._tolls.is_empty(), "and none ring where there's no church in reach")


func _check_steps() -> void:
	var all := true
	for k in GroundMap.KINDS.size():
		var g := Footsteps.ground_of(k)
		all = all and Footsteps.GROUND_DB.has(g)
	_check(all, "every kind of ground has a step")
	_check(Footsteps.ground_of(GroundMap.PAVED) == "pave" and Footsteps.ground_of(GroundMap.LAWN) == "grass"
		and Footsteps.ground_of(GroundMap.GRAVEL) == "gravel" and Footsteps.ground_of(GroundMap.FIELD) == "soft",
		"pavement, lawn, gravel and a field each sound their own")


func _check_town() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var world: Node = main.get_node("World")
	if not world.is_built:
		await world.built
	for i in 30:
		await process_frame
	var player := main.get("player") as PlayerController
	var amb := main.get_node_or_null("WorldAmbience") as WorldAmbience
	var feet := main.get_node_or_null("Footsteps") as Footsteps
	_check(amb != null and feet != null, "the town has its ambience and the player's footsteps")
	if amb == null or feet == null:
		return
	if player.vehicle != null:
		main.call("unseat_player")
		for i in 120:
			await process_frame
	# Walked as the computer walks people: a wish to go, no keys.
	player.input_enabled = false
	player.bot_wish = -player.global_basis.z
	var from := player.global_position
	var grounds := {}
	for i in 360:
		await process_frame
		if feet.last_ground != "":
			grounds[feet.last_ground] = true
	player.bot_wish = Vector3.ZERO
	player.input_enabled = true
	var went := Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()
	_check(feet.steps >= 6, "walking six seconds takes steps (%d in %.1f m, on %s)" % [feet.steps, went, ", ".join(grounds.keys())])
	var playing := 0
	for bed: String in amb._beds:
		if (amb._beds[bed] as AudioStreamPlayer).playing:
			playing += 1
	_check(playing == amb._beds.size(), "every bed plays (%d of %d)" % [playing, amb._beds.size()])
	print("AMBIENCE      at the start: water %.2f, trees %.2f, open %.2f, built %.2f; %d birds singing" % [
		amb.around.x, amb.around.y, amb.around.z, amb.around.w, amb._singers.size()])
	# The waterfront (the most harbour with land in reach, as _check_beds finds it).
	var best := Vector3.ZERO
	var best_v := -1.0
	for iz in range(0, amb._h, 3):
		for ix in range(0, amb._w, 3):
			var x := amb._origin.x + (ix + 0.5) * amb._cell
			var z := amb._origin.y + (iz + 0.5) * amb._cell
			if Vector2(x, z).length() > 1500.0:
				continue # near the middle of town, where the streets are
			var a := amb.around_at(Vector3(x, 0.0, z))
			var v := a.x * (1.0 - a.x) * 4.0 if a.x < 0.9 else 0.0
			if v > best_v and amb.sample(x, z).x < 0.5:
				best_v = v
				best = Vector3(x, 0.0, z)
	var terrain: Terrain = (world as WorldBuilder).terrain
	main.call("send_player_to", Transform3D(Basis(), Vector3(best.x, terrain.height_at(best.x, best.z) + 1.0, best.z)))
	for i in 600:
		await process_frame
	var lv := WorldAmbience.bed_levels(amb.around, GameClock.hour())
	_check(float(lv["harbour"]) > 0.5, "sent to the waterfront (%.0f, %.0f), the harbour comes up (%.2f)" % [best.x, best.z, lv["harbour"]])
