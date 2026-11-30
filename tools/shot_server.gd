extends SceneTree
## Keeps the game running and takes screenshots on request, so checking a
## change doesn't mean loading the town again for every picture. Started
## and fed by tools/shot.sh; see there for how to use it.
##
## Requests are files in --dir (default /tmp/tca-shots): NAME.req holding
## one shot per line, "name:x,z,yaw,pitch[,lift]" as in tools/capture.gd
## (yaw 0 looks north, 90 west; lift is metres above the ground, default
## 1.7). Each picture is saved as name.png in the same folder, then NAME.done
## lists them with how long each took. A request reading "quit" stops it.
##
## Why it's quick where capture.gd is slow: on a computer with no graphics
## card every frame is drawn in software, about one a second, and the town
## streams in a few chunks per frame. Here nothing is drawn while the town
## round the camera streams in (the frames fly by and the chunk builders get
## every core); drawing comes back on for the few frames each picture needs.
##
## With --no-hud every canvas layer (the HUD, the minimap, prompts) is hidden
## for each picture: just the town, for the branding's screenshots.
##
## "+ad_..." puts one car in front of the camera for a picture (see
## _ad_car). A shot whose name ends in "+cast" (downtown+cast:0,0,0,-6) gets a parked
## car and a few people on foot in front of the camera, the same every time,
## so the style tour (tools/style_tour.sh) shows the cars and people in the
## town, not just the town.
##
## A shot whose name has "+flicker" in it (lot+flicker:..., or after
## "+cast": spot+cast+flicker:...) is a little
## sideways look instead: FLICKER_FRAMES pictures, the camera turned a
## third of a 3D pixel further each time, saved as name_f0.png and on, for
## tools/flicker.py to measure what crawls (see there).
##
## The game watches data/edits.json as usual, so map editor changes show up
## in the next picture without a restart. Changes to scripts, shaders,
## scenes or map_config.json need a fresh start, which shot.sh does by itself.

const POLL := 0.2
## Frames drawn before each picture is saved: lets the sky, shadows and
## screen-space effects settle.
const DRAW_FRAMES := 3
## Most seconds to wait for the town to stream in round a new spot.
const SETTLE_MAX := 180
## A "+flicker" shot: how many frames, and how far the camera turns between
## them, in pixels of the 3D picture (as drawn, before it's stretched up).
const FLICKER_FRAMES := 8
const FLICKER_STEP_PX := 0.33

var _dir := "/tmp/tca-shots"
var _main: Node
var _world: Node
var _cam: Camera3D
var _no_hud := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			_dir = a.trim_prefix("--dir=")
		elif a == "--no-hud":
			_no_hud = true
	DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = false
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	current_scene = _main
	await process_frame
	_world = _main.get_node("World")
	if not _world.is_built:
		await _world.built
	var menu := root.get_node_or_null("TitleMenu")
	if menu != null:
		await process_frame
		menu.call("_resume")
	_cam = Camera3D.new()
	_cam.fov = 70.0
	# The game camera's far plane (scenes/camera/camera_rig.tscn): the distant
	# town is only built out to it (ChunkStreamer._distant), so show what
	# the game shows.
	_cam.far = 900.0
	root.add_child(_cam)
	_write("server.ready", "%d\n" % (Time.get_ticks_msec() - t0))
	print("SHOTS ready in %d ms, watching %s" % [Time.get_ticks_msec() - t0, _dir])
	while true:
		var reqs := Array(DirAccess.get_files_at(_dir)).filter(func(f: String) -> bool: return f.ends_with(".req"))
		reqs.sort()
		for f: String in reqs:
			var path := _dir.path_join(f)
			var text := FileAccess.get_file_as_string(path)
			DirAccess.remove_absolute(path)
			if text.strip_edges() == "quit":
				_write("server.stopped", "")
				quit()
				return
			var report := PackedStringArray()
			for line in text.split("\n", false):
				line = line.strip_edges()
				if line != "":
					report.append(await _shot(line))
			_write(f.get_basename() + ".done", "\n".join(report) + "\n")
		await create_timer(POLL).timeout


func _shot(spec: String) -> String:
	var t := Time.get_ticks_msec()
	var parts := spec.split(":", true, 1)
	if parts.size() != 2:
		return "ERROR bad shot '%s' (want name:x,z,yaw,pitch[,lift])" % spec
	var nm := parts[0]
	var v := parts[1].split_floats(",")
	if v.size() < 4:
		return "ERROR bad shot '%s' (want name:x,z,yaw,pitch[,lift])" % spec
	var pos := Vector2(v[0], v[1])
	var lift := v[4] if v.size() > 4 else 1.7
	# The player stands a few metres behind the camera, out of shot.
	var player: Node3D = _main.get_node("Player")
	var back := Vector2(sin(deg_to_rad(v[2])), cos(deg_to_rad(v[2]))) * 6.0
	player.global_position = _world.terrain.at(pos + back, 0.5)
	_cam.global_position = _world.terrain.at(pos, lift)
	_cam.rotation = Vector3(deg_to_rad(v[3]), deg_to_rad(v[2]), 0.0)
	_cam.make_current()
	_clear_cast()
	# Stream the town in round the camera without drawing it.
	RenderingServer.render_loop_enabled = false
	await _settle()
	var settled := Time.get_ticks_msec() - t
	if nm.contains("+cast"):
		await _cast()
	var ad := nm.find("+ad_")
	if ad >= 0:
		await _ad_car(nm.substr(ad + 4).split("+")[0])
	if _no_hud:
		_hide_canvas(root)
	RenderingServer.render_loop_enabled = true
	for i in DRAW_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var out := _dir.path_join(nm + ".png")
	if nm.contains("+flicker"):
		var vp := root.get_viewport()
		var w := float(vp.get_visible_rect().size.x) * vp.scaling_3d_scale
		var aspect := float(vp.get_visible_rect().size.x) / float(vp.get_visible_rect().size.y)
		var hfov := 2.0 * atan(tan(deg_to_rad(_cam.fov) * 0.5) * aspect)
		var step := hfov / w * FLICKER_STEP_PX
		var yaw0 := _cam.rotation.y
		for i in FLICKER_FRAMES:
			_cam.rotation.y = yaw0 + step * i
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(_dir.path_join("%s_f%d.png" % [nm, i]))
		_cam.rotation.y = yaw0
		out = _dir.path_join("%s_f0.png" % nm)
	else:
		root.get_texture().get_image().save_png(out)
	# What the last frame drew (draw calls, triangles, objects), to compare a
	# change at the same spot.
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var objs := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	# Of those calls, how many were the sun's shadow pass.
	var shadow_calls := RenderingServer.viewport_get_render_info(root.get_viewport_rid(),
		RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	RenderingServer.render_loop_enabled = false
	return "%s  (%.1f s: %.1f s streaming the town in, %.1f s drawing; %d draw calls (%d of them shadows), %.2fM triangles, %d objects)" % [
		out, (Time.get_ticks_msec() - t) / 1000.0, settled / 1000.0, (Time.get_ticks_msec() - t - settled) / 1000.0,
		calls, shadow_calls, tris / 1e6, objs]


## Waits (frames running, nothing drawn) until every chunk in view range
## round the camera is built, or SETTLE_MAX seconds.
func _settle() -> void:
	var st: Node = _world.streamer
	st.refresh()
	var t0 := Time.get_ticks_msec()
	var last_note := t0
	var last_check := t0
	while not st.is_settled():
		await process_frame
		var now := Time.get_ticks_msec()
		# With nothing drawn the frames fly by and the game's clock barely
		# moves, so the streamer's own check (every 0.2 s of game time) would
		# hardly ever come round: ask it to look for missing chunks on the
		# wall clock instead.
		if now - last_check > 100:
			last_check = now
			st.refresh()
		if now - t0 > SETTLE_MAX * 1000.0:
			print("SHOTS gave up waiting after %d s: near=%d far=%d jobs=%s done=%d" % [SETTLE_MAX, st._near.size(), st._far.size(), st._jobs.keys(), st._done.size()])
			return
		if now - last_note > 10000:
			last_note = now
			var miss_near: Array = st._cells_within(st._focus, st._detail()).filter(func(c: Vector2i) -> bool: return not st._near.has(c))
			var miss_fac: Array = st._cells_within(st._focus, st._facade_r()).filter(func(c: Vector2i) -> bool: return not st._facade.has(c))
			var miss_far: Array = st._cells_within(st._focus, st._distant()).filter(func(c: Vector2i) -> bool: return not st._near.has(c) and not st._far.has(c))
			print("SHOTS waiting: near=%d far=%d jobs=%d done=%d missing near=%d facade=%d far=%d frames=%d" % [st._near.size(), st._far.size(), st._jobs.size(), st._done.size(), miss_near.size(), miss_fac.size(), miss_far.size(), Engine.get_process_frames()])
	await process_frame


func _hide_canvas(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
		elif c is Control and c.get_parent() == root:
			(c as Control).visible = false
		else:
			_hide_canvas(c)


func _write(file: String, text: String) -> void:
	var f := FileAccess.open(_dir.path_join(file), FileAccess.WRITE)
	f.store_string(text)
	f.close()


var _cast_nodes: Array = []


## "+ad_MODEL_N_DIST_TURN" (spot+ad_halfton_0_9_40:...): one car for a
## picture, as an ad would pose it: MODEL in its colour N, DIST metres in
## front of the camera, turned TURN degrees from facing the camera (40 is a
## front three-quarter). Nothing else is placed.
func _ad_car(spec: String) -> void:
	var parts := spec.split("_")
	var id := parts[0]
	var n := int(parts[1]) if parts.size() > 1 else 0
	var dist := float(parts[2]) if parts.size() > 2 else 9.0
	var turn := deg_to_rad(float(parts[3])) if parts.size() > 3 else 0.7
	var fwd := -_cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var m := CarModels.get_model(id)
	var cols: Array = m["colours"]
	var car := Car.new()
	car.model_id = id
	car.paint = Color.html(cols[n % cols.size()])
	root.add_child(car)
	car.freeze = true
	var p: Vector3 = _cam.global_position + fwd * dist
	car.global_position = _world.terrain.at(Vector2(p.x, p.z), 0.0) + Vector3.UP * 0.05
	car.look_at(car.global_position - fwd.rotated(Vector3.UP, turn), Vector3.UP)
	car.set_physics_process(false)
	car._animate(0.0)
	_cast_nodes.append(car)
	for i in 2:
		await process_frame


func _clear_cast() -> void:
	for n: Node in _cast_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_cast_nodes.clear()


## Two parked cars and four people on foot in front of the camera, placed
## and dressed the same way every time (seeded).
func _cast() -> void:
	var fwd := -_cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	var at := func(f: float, r: float) -> Vector3:
		var p: Vector3 = _cam.global_position + fwd * f + right * r
		return _world.terrain.at(Vector2(p.x, p.z), 0.0)
	for c: Array in [["civique", 9.0, 3.6, 0.0], ["pony_gt", 15.0, 6.0, PI]]:
		var m := CarModels.get_model(c[0])
		var car := Car.new()
		car.model_id = c[0]
		car.paint = Color.html(m["colours"][0])
		root.add_child(car)
		car.freeze = true
		car.global_position = at.call(c[1], c[2]) + Vector3.UP * 0.05
		car.look_at(car.global_position + fwd.rotated(Vector3.UP, c[3]), Vector3.UP)
		car.set_physics_process(false)
		car._animate(0.0)
		_cast_nodes.append(car)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 4:
		var h := HumanoidModel.new()
		h.set_appearance(HumanoidModel.random_appearance(rng))
		root.add_child(h)
		h.global_position = at.call(5.5 + i * 1.3, -1.6 + float(i % 2) * 1.4)
		h.look_at(h.global_position - fwd.rotated(Vector3.UP, 0.6 - i * 0.4), Vector3.UP)
		_cast_nodes.append(h)
	for i in 2:
		await process_frame
