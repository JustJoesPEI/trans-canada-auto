extends SceneTree
## How fast the town map (scripts/ui/world_map.gd) draws, with a real
## renderer: opens it over an empty 3D scene, sits still, pans, zooms in and
## out, and prints the frame times for each.
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
##       godot --rendering-driver vulkan --resolution 1600x900 --path . --script res://tools/map_frames.gd
##
## `-- --shot=file.png` also saves a picture of it, zoomed in (a name
## with "+find" has "40 kent" typed in the address box and taken).

class FakeWorld extends Node:
	signal built
	var data: StreetData
	var network: RoadNetwork
	var terrain: Terrain
	var boundary := PackedVector2Array()
	var is_built := true

	func is_in_play_area(_p: Vector2) -> bool:
		return true

	func street_name_at(_p: Vector2, _max_dist := 25.0) -> String:
		return ""


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _measure(what: String, n: int, each: Callable) -> void:
	var times: Array[float] = []
	RenderingServer.force_draw(false)
	var last := Time.get_ticks_usec()
	for i in n:
		each.call(i)
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	print("MAPFRAMES %-22s avg %6.1f ms  median %6.1f  worst %6.1f" % [what, sum / n, times[n / 2], times[-1]])


func _run() -> void:
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	var menu := root.get_node_or_null("TitleMenu")
	if menu != null:
		menu.set("_open", false)
		if menu.get("_loading") is Control:
			(menu.get("_loading") as Control).visible = false
	var data := StreetData.load_from("res://data/map_config.json")
	var world := FakeWorld.new()
	world.data = data
	world.network = RoadNetwork.new(data)
	world.terrain = Terrain.load_from(str(data.config.get("elevation")))
	root.add_child(world)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var player := Node3D.new()
	root.add_child(player)
	var hud := Hud.new()
	root.add_child(hud)
	await _frames(2)
	hud.minimap.setup(world, player)
	hud.gps.setup(world, player)
	hud.world_map.setup(world, player, hud.gps, hud.minimap)
	var map := hud.world_map
	player.global_position = Vector3(0, 0, 0)
	await _frames(30)
	await _measure("closed", 60, func(_i: int) -> void: pass)
	var t0 := Time.get_ticks_usec()
	var lists := {}
	for e in world.network.edges:
		var c := e.bounds.get_center()
		var key := Vector2i(floori(c.x / WorldMap.TILE), floori(c.y / WorldMap.TILE))
		if not lists.has(key):
			lists[key] = []
		lists[key].append(e)
	var dummy := Node2D.new()
	root.add_child(dummy)
	for key in lists:
		WorldMap._draw_streets(dummy, lists[key], 2.0)
	print("MAPFRAMES streets drawn again: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	t0 = Time.get_ticks_usec()
	map._fill_list()
	print("MAPFRAMES list filled: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	t0 = Time.get_ticks_usec()
	map.refresh_tab()
	print("MAPFRAMES tab: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await _frames(3)
	t0 = Time.get_ticks_usec()
	map.open()
	await process_frame
	print("MAPFRAMES opening took %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await _frames(10)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			map.zoom = 1.2
			map.centre = Vector2(200, 300)
			if a.contains("+find"):
				map._find.text = "40 kent"
				map._fill_list()
				map._take_first_found()
			await _frames(5)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(a.trim_prefix("--shot="))
	await _measure("open, still", 60, func(_i: int) -> void: pass)
	await _measure("panning", 60, func(_i: int) -> void: map.centre += Vector2(8, 0) / map.zoom)
	await _measure("zooming", 60, func(i: int) -> void: map._zoom_at(map._view.size * 0.5, 1.03 if i < 30 else 1 / 1.03))
	map.zoom = WorldMap.ZOOM_MIN
	await _frames(5)
	await _measure("all town, still", 60, func(_i: int) -> void: pass)
	await _measure("all town, panning", 60, func(_i: int) -> void: map.centre += Vector2(8, 0) / map.zoom)
	map.close()
	quit()
