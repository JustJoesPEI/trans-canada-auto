extends SceneTree
## How many draw calls the minimap costs, with the real renderer, piece by
## piece: the card with nothing on it, then with the streets, their names,
## the water, a route and a waypoint, and wanted (the ticket and the search
## area), at a busy spot downtown.
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
##       godot --rendering-driver vulkan --path . --script res://tools/minimap_calls.gd
##
## Prints "MMCALLS <what> <draw calls>". The old round disc was 9 to 17 at
## view_budget.gd's spots (2D: HUD/Minimap).

class FakeWorld extends Node:
	var network: RoadNetwork
	var terrain: Terrain
	var is_built := true


func _initialize() -> void:
	_run.call_deferred()


func _calls() -> int:
	for i in 4:
		await process_frame
	return RenderingServer.viewport_get_render_info(root.get_viewport_rid(),
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)


func _run() -> void:
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
	root.size = Vector2i(1600, 900)
	var data := StreetData.load_from("res://data/map_config.json")
	var world := FakeWorld.new()
	world.network = RoadNetwork.new(data)
	world.terrain = Terrain.load_from(str(data.config.get("elevation")))
	root.add_child(world)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var player := Node3D.new()
	root.add_child(player)
	player.global_position = Vector3(125, 0, 137)
	var layer := CanvasLayer.new()
	layer.layer = 128
	root.add_child(layer)
	var base: int = await _calls()
	print("MMCALLS empty screen %d" % base)
	var mm := Minimap.new()
	layer.add_child(mm)
	var n: int = await _calls()
	print("MMCALLS the card, nothing on it %d" % (n - base))
	mm.setup(world, player)
	n = await _calls()
	print("MMCALLS with the streets and names %d" % (n - base))
	for t: Dictionary in mm._tiles:
		if t.get("names") != null:
			(t["names"] as Node2D).hide()
	mm.set_process(false)
	n = await _calls()
	print("MMCALLS   (names hidden %d)" % (n - base))
	mm.set_process(true)
	var t0 := Time.get_ticks_msec()
	while mm.find_child("Water", true, false) == null and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	n = await _calls()
	print("MMCALLS with the water %d" % (n - base))
	var gps := Gps.new()
	root.add_child(gps)
	gps.setup(world, player)
	gps.set_waypoint(Vector3(-60, 0, 20), "Tenner's guy")
	t0 = Time.get_ticks_msec()
	while gps.route.size() < 2 and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	n = await _calls()
	print("MMCALLS with a route and the waypoint %d" % (n - base))
	var wanted: Node = root.get_node("Wanted")
	wanted.set("auto_tick", false)
	wanted.set("target", player)
	wanted.call("debug_set_level", 2)
	mm.set_search_circle(player.global_position + Vector3(30, 0, -40), 110.0)
	n = await _calls()
	print("MMCALLS wanted %d" % (n - base))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			root.get_texture().get_image().save_png(a.trim_prefix("--shot="))
	quit()
