extends SceneTree
## A studio for what people hold and how they handle it, without the town:
## every weapon on the bench, a person holding each one up, and the clips
## (a shot's recoil, each reload, the pump, a jar thrown). Run it with a
## real renderer:
##
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" \
##       godot --path . --rendering-driver vulkan --resolution 1280x720 --fixed-fps 30 \
##       --script res://tools/weapon_studio.gd -- --out=/tmp/weapons [--scene=bench,hold,clips] \
##       [--clip=fire,reload,pump,throw,bomb] [--weapon=islander,...]
##
## bench: OUT/bench.png (side on) and OUT/bench_34.png (from above, in front).
## hold: OUT/hold_ID_front.png and OUT/hold_ID_back.png for each weapon.
## flight: a jar thrown and a paint bomb fired across the pad (PaintShots
##   draws them), filmed from the side as OUT/flight_jar/ and OUT/flight_bomb/,
##   with a close look at each in the air (OUT/air_jar.png, OUT/air_bomb.png).
## clips: numbered frames (30 fps) in OUT/CLIP_ID/, and OUT/CLIP_ID.png, a
##   contact sheet of every third frame. Join frames with ffmpeg.
##
## Prints one "STUDIO" line per picture or clip saved.

const FPS := 30.0
const IDS := ["islander", "farmhand", "lobbyist", "jam_jars", "tourist_season"]

var _args := {}
var _stage: Node3D
var _cam: Camera3D
var _out := "/tmp/weapons"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() == 2 else "1"
	_run.call_deferred()


func _run() -> void:
	for n in ["TitleMenu", "FieldNotes"]:
		var node := root.get_node_or_null(n)
		if node != null:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			for c in node.get_children():
				if c is CanvasLayer:
					(c as CanvasLayer).visible = false
	_out = str(_args.get("out", "/tmp/weapons"))
	DirAccess.make_dir_recursive_absolute(_out)
	var ids: Array = Array(str(_args.get("weapon", ",".join(IDS))).split(","))
	for scene: String in str(_args.get("scene", "bench,hold,clips")).split(","):
		_make_stage()
		match scene:
			"bench":
				await _bench(ids)
			"hold":
				await _hold(ids)
			"clips":
				await _clips(ids)
			"flight":
				await _flight()
		_stage.free()
		await process_frame
	quit()


func _make_stage() -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.38, 0.52, 0.72)
	sm.sky_horizon_color = Color(0.72, 0.76, 0.8)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	_stage.add_child(sun)
	var pad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pad.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.3, 0.31)
	pad.material_override = mat
	_stage.add_child(pad)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.02
	_stage.add_child(_cam)
	_cam.current = true


func _look(from: Vector3, at: Vector3) -> void:
	_cam.position = from
	_cam.look_at(at)


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := "%s/%s.png" % [_out, name]
	root.get_texture().get_image().save_png(path)
	print("STUDIO ", path)


## The mesh for a weapon (what's held; a jar for the jars).
static func _mesh(id: String) -> Mesh:
	return MarkerModel.mesh_for(id)


## Puts `id` in a person's hands.
static func _arm(m: HumanoidModel, id: String) -> void:
	m.weapon_id = id


func _person(seed_text: String) -> HumanoidModel:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var m := HumanoidModel.new()
	var look := HumanoidModel.random_appearance(rng)
	look["carry"] = "" # both hands free for the weapon
	m.set_appearance(look)
	return m


## Every weapon side on, on a low bench, muzzles to the left.
func _bench(ids: Array) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.55, 0.42, 0.3)
	for i in ids.size():
		var x := float(i) * 1.5
		var bench := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2, 0.04, 0.5)
		bench.mesh = bm
		bench.material_override = wood
		bench.position = Vector3(x, 0.8, 0)
		_stage.add_child(bench)
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(str(ids[i]))
		# Muzzle to the camera's left (-X), standing on the bench.
		mi.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x, 0.92, 0.0))
		_stage.add_child(mi)
		if bool(MarkerModel.spec(str(ids[i])).get("pump", false)):
			var pump := MeshInstance3D.new()
			pump.mesh = MarkerModel.pump_mesh()
			mi.add_child(pump)
		_cam.fov = 38.0
		_look(Vector3(x - 0.08, 0.98, 1.25), Vector3(x - 0.08, 0.96, 0.0))
		await _shot("bench_%s" % ids[i])
		_look(Vector3(x - 0.75, 1.3, 0.8), Vector3(x - 0.08, 0.96, 0.0))
		await _shot("bench_%s_34" % ids[i])


## A person holding each one up, from the front-right and over the shoulder.
func _hold(ids: Array) -> void:
	for id: String in ids:
		var m := _person("weapon-studio")
		_stage.add_child(m)
		_arm(m, id)
		m.aim = 1.0
		m.aim_pitch = 0.05
		for i in 20:
			await process_frame
		_cam.fov = 35.0
		_look(Vector3(1.4, 1.6, -1.9), Vector3(0.1, 1.35, -0.2))
		await _shot("hold_%s_front" % id)
		_look(Vector3(0.75, 1.75, 1.3), Vector3(0.1, 1.4, -0.6))
		await _shot("hold_%s_back" % id)
		_look(Vector3(2.3, 1.45, -0.2), Vector3(0.0, 1.3, -0.2))
		await _shot("hold_%s_side" % id)
		m.free()
		await process_frame


## Films `secs` into OUT/NAME/, calling `each` with the time first, and
## saves a contact sheet of every third frame.
func _film(name: String, secs: float, each: Callable) -> void:
	var dir := "%s/%s" % [_out, name]
	DirAccess.make_dir_recursive_absolute(dir)
	var frames: Array[Image] = []
	var n := int(secs * FPS)
	for i in n:
		each.call(float(i) / FPS)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("%s/f%04d.png" % [dir, i])
		if i % 3 == 0:
			frames.append(img)
	# Contact sheet: 6 across, each a third the size.
	var w := frames[0].get_width() / 3
	var h := frames[0].get_height() / 3
	var cols := 6
	var rows := ceili(frames.size() / float(cols))
	var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGBA8)
	for i in frames.size():
		var f := frames[i]
		f.convert(Image.FORMAT_RGBA8)
		f.resize(w, h)
		sheet.blit_rect(f, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png("%s/%s.png" % [_out, name])
	print("STUDIO ", dir, " (", n, " frames)")


func _clips(ids: Array) -> void:
	var clips := str(_args.get("clip", "fire,reload,throw"))
	for id: String in ids:
		var w := PaintWeapons.get_weapon(id)
		var m := _person("weapon-studio")
		_stage.add_child(m)
		_arm(m, id)
		m.aim = 1.0
		m.aim_pitch = 0.05
		for i in 20:
			await process_frame
		_cam.fov = 35.0
		var grenade := str(w.get("kind", "")) == "grenade"
		# Shots and the throw from the right side, a little in front; the
		# reload from the front left, where the hand works.
		_look(Vector3(2.2, 1.5, -0.9), Vector3(0.0, 1.38, -0.35))
		if "fire" in clips and not grenade:
			var every := 1.0 / maxf(float(w.get("fire_rate", 2.0)), 0.5)
			var state := {"next": 0.2}
			await _film("fire_%s" % id, 2.0, func(t: float) -> void:
				if t >= state["next"] and t < 1.4:
					m.recoil(1.0)
					state["next"] = t + every
			)
		_look(Vector3(-1.5, 1.6, -1.5), Vector3(0.0, 1.3, -0.3))
		if "reload" in clips and not grenade:
			var rt := float(w.get("reload_time", 1.6))
			await _film("reload_%s" % id, rt + 0.6, func(t: float) -> void:
				m.reload = clampf((t - 0.2) / rt, 0.0, 1.0) if t >= 0.2 and t < 0.2 + rt else -1.0
			)
		_look(Vector3(2.4, 1.6, 0.2), Vector3(0.0, 1.45, -0.3))
		if "throw" in clips and grenade:
			await _film("throw_%s" % id, 2.0, func(t: float) -> void:
				m.throw_hold = t >= 0.2 and t < 0.9
				if t >= 0.9 and t < 0.9 + 0.5 / FPS:
					m.recoil()
			)
		m.free()
		await process_frame


## A jar and a bomb in flight, landing, and bursting.
func _flight() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.GROUND | Layers.SOLID
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	ground.add_child(shape)
	_stage.add_child(ground)
	var shots := PaintShots.new()
	_stage.add_child(shots)
	for id: String in ["jam_jars", "tourist_season"]:
		var w := PaintWeapons.get_weapon(id)
		var name := "jar" if id == "jam_jars" else "bomb"
		var speed := float(w.get("speed", 16.0))
		# Aimed to come down about 9 m off.
		var up := asin(clampf(9.0 * PaintWeapons.GRAVITY / (speed * speed), 0.0, 1.0)) * 0.5
		var dir := Vector3(0.0, sin(up), -cos(up))
		_cam.fov = 40.0
		_look(Vector3(2.6, 1.8, -0.8), Vector3(0.0, 1.5, -1.2))
		var state := {"fired": false, "at": Vector3(0.0, 1.5, 0.0)}
		# Following it from the side, 2.5 m off; still once it's burst.
		await _film("flight_%s" % name, 2.6, func(t: float) -> void:
			if not state["fired"] and t >= 0.1:
				state["fired"] = true
				shots.fire(Vector3(0.0, 1.5, 0.0), dir, null, w)
			var seen := _drawn_lob(shots)
			if seen != Vector3.INF:
				state["at"] = seen
			_look(state["at"] + Vector3(1.4, 0.25, 0.35), state["at"])
		)
		# Close up in the air, held still.
		shots.fire(Vector3(0.0, 1.5, 0.0), dir, null, w)
		for i in 10:
			await process_frame
		shots.process_mode = Node.PROCESS_MODE_DISABLED
		var at := _drawn_lob(shots)
		_cam.fov = 30.0
		_look(at + Vector3(0.9, 0.12, 0.2), at)
		await _shot("air_%s" % name)
		shots.process_mode = Node.PROCESS_MODE_INHERIT
		for i in 180:
			await physics_frame


## Where the jar or bomb in flight was last drawn (INF when there's none).
static func _drawn_lob(shots: PaintShots) -> Vector3:
	for d: Variant in shots.get("_lob_draw"):
		if d is MultiMeshInstance3D and (d as MultiMeshInstance3D).multimesh.visible_instance_count > 0:
			return (d as MultiMeshInstance3D).multimesh.get_instance_transform(0).origin
	return Vector3.INF
