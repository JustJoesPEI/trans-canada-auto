extends SceneTree
## Builds every chunk of the town (or the ones round -- --at=x,z) and says
## where the painted signs went (SignArt, SignSpots): how many of each, the
## ones placed nowhere, the busiest chunks, and a spot for each sign to
## look at with tools/shot.sh.
##
##     godot --headless --path . --script res://tools/sign_art_check.gd
##     godot --headless --path . --script res://tools/sign_art_check.gd -- --at=-1200,-2300 --radius=1
##
## Fails (exit 1) if a sign in data/sign_art.json has no picture.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	var data := StreetData.load_from("res://data/map_config.json")
	var net := RoadNetwork.new(data)
	RoadMesher.prepare(net, data)
	var terrain := Terrain.load_from(str(data.config.get("elevation")))
	RoadMesher.seat_bridges(net, terrain)
	RoadMesher.smooth_streets(net, terrain)
	Materials.get_shared()
	StreetProps.prepare()
	ChunkBuilder.coarse_mask = load(str(data.config.get("ground_mask"))) as Texture2D
	var bad := 0
	for id: String in SignArt.catalogue():
		if not ResourceLoader.exists(SignArt.DIR + str(SignArt.catalogue()[id].get("page", "")) + ".png"):
			print("SIGNS FAIL no picture for %s" % id)
			bad += 1
	var keys: Array[Vector2i] = []
	if args.has("at"):
		var at := str(args["at"]).split_floats(",")
		var c := Vector2i(floori(at[0] / data.chunk_size), floori(at[1] / data.chunk_size))
		var r := int(args.get("radius", "0"))
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				keys.append(c + Vector2i(dx, dz))
	else:
		for cx in range(-40, 41):
			for cz in range(-40, 41):
				if data.has_chunk(cx, cz):
					keys.append(Vector2i(cx, cz))
	var count := {}
	var where_at := {}
	var per_chunk := {}
	var total := 0
	for k in keys:
		if not data.has_chunk(k.x, k.y):
			continue
		var node := ChunkBuilder.build(data, net, terrain, k.x, k.y, false)
		var n := 0
		for mi: Node in node.find_children("Sign_*", "MeshInstance3D", true, false):
			var id := str(mi.name).trim_prefix("Sign_")
			if not SignArt.has(id):
				continue # a sign of another kind, or a shadow
			count[id] = int(count.get(id, 0)) + 1
			var p := (mi.get_parent() as Node3D).position
			if not where_at.has(id):
				where_at[id] = p
			n += 1
		per_chunk[k] = n
		total += n
		node.free()
	var ids := SignArt.catalogue().keys()
	ids.sort()
	var none: Array[String] = []
	for id: String in ids:
		if count.has(id):
			var p: Vector3 = where_at[id]
			print("SIGN %-16s %4d  e.g. tools/shot.sh %s:%.0f,%.0f,0,-5" % [id, int(count[id]), id, p.x, p.z + 6.0])
		else:
			none.append(id)
	var busiest := per_chunk.keys()
	busiest.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return int(per_chunk[a]) > int(per_chunk[b]))
	print("SIGNS %d placed in %d chunks; %d of %d signs used; busiest %s" % [total, keys.size(), count.size(), ids.size(),
		", ".join(busiest.slice(0, 5).map(func(c: Vector2i) -> String: return "%s:%d" % [c, per_chunk[c]]))])
	if not none.is_empty():
		print("SIGNS placed nowhere: %s" % ", ".join(none))
	quit(1 if bad > 0 else 0)
