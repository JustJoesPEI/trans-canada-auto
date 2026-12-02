extends SceneTree
## Works out where Delayed & Lost's recoveries can be (RecoveryJobs.scan):
## every spot beside a named street with the right ground under a car,
## from the ground maps and the streets, and writes data/recovery_spots.json.
## Run it again after the ground masks (tools/make_ground_mask.py) or the
## streets change:
##
##   godot --headless --path . --script res://tools/make_recovery_spots.gd
##
## then keep only the field spots a pickup can really pull a car out of:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/haul_check.gd -- --only=recovery --all --prune


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	var world: WorldBuilder = main.get_node("World")
	if not world.is_built:
		await world.built
	var dl := DelayedLost.find(self)
	var out := {"_comment": "Where Delayed & Lost's recoveries can be: [x, z, road x, road z, along x, along z, street] in game metres. Made by tools/make_recovery_spots.gd from the ground maps and the streets; run it again when either changes. left_out: [x, z] of field spots a pickup on a strap couldn't pull out (tools/haul_check.gd --all --prune), kept out when the list is made again."}
	# Spots proven no good before stay out (within 3 m of one).
	var left_out: Array = []
	var f0 := FileAccess.open(RecoveryJobs.SPOTS_FILE, FileAccess.READ)
	if f0 != null:
		var j: Variant = JSON.parse_string(f0.get_as_text())
		if j is Dictionary:
			left_out = (j as Dictionary).get("left_out", [])
	out["left_out"] = left_out
	for kind: String in RecoveryJobs.KINDS:
		var t0 := Time.get_ticks_msec()
		out[kind] = dl.recovery.scan(kind).filter(func(sp: Array) -> bool:
			for b: Array in left_out:
				if Vector2(sp[0], sp[1]).distance_to(Vector2(b[0], b[1])) < 3.0:
					return false
			return true)
		var streets := {}
		for sp: Array in out[kind]:
			streets[sp[6]] = true
		print("SPOTS %s: %d spots on %d streets (%.1f s)" % [kind, (out[kind] as Array).size(), streets.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	var f := FileAccess.open(RecoveryJobs.SPOTS_FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", false) + "\n")
	f.close()
	quit()
